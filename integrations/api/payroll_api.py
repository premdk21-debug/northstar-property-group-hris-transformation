"""Simulated payroll API for the fictional Northstar Property Group project.

Start it:  python payroll_api.py        (stop with Ctrl + C)
It runs only on this computer, at http://localhost:8000, and needs no installs.

  GET  /health                       is the API running?
  POST /api/v1/employee-changes      HRIS sends an approved change
  GET  /api/v1/employees/E01024      what payroll has accepted for an employee

Payroll uses its own job codes. job_code_map.json translates HRIS job IDs into
payroll codes. The file is created on first start with JOB-012 left out ON
PURPOSE, so the first request for that job fails with MISSING_JOB_MAPPING.
Accepted changes are kept in memory and are lost when the API stops.
"""
import json
import re
from datetime import date, datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PORT = 8000
MAP_FILE = Path(__file__).with_name("job_code_map.json")
LEFT_OUT = "JOB-012"            # Assistant Property Manager: the deliberate error
employees = {}                  # employeeId -> latest accepted record
processed = {}                  # transactionId -> (request, response)


def create_map():
    if not MAP_FILE.exists():
        jobs = {f"JOB-{n:03d}": f"PR-{1000 + n}" for n in range(1, 61)}
        del jobs[LEFT_OUT]
        MAP_FILE.write_text(json.dumps(jobs, indent=2), encoding="utf-8")


def problem(status, code, message, transaction=None):
    return status, {"status": "Failed", "transactionId": transaction,
                    "errorCode": code, "errorMessage": message}


def check(data):
    """Return a message describing the first bad field, or None."""
    if not isinstance(data, dict):
        return "The body must be a JSON object."
    job, pay = data.get("assignment"), data.get("compensation")
    if not isinstance(job, dict) or not isinstance(pay, dict):
        return "assignment and compensation are required."
    rules = [("transactionId", data.get("transactionId"), r"TRF-\d{5}"),
             ("employeeId", data.get("employeeId"), r"E\d{5}"),
             ("assignment.propertyId", job.get("propertyId"), r"NPG-\d{4}"),
             ("assignment.jobId", job.get("jobId"), r"JOB-\d{3}"),
             ("assignment.workState", job.get("workState"), r"[A-Z]{2}")]
    for name, value, pattern in rules:
        if not isinstance(value, str) or not re.fullmatch(pattern, value):
            return f"{name} is missing or not in the right format."
    try:
        date.fromisoformat(data.get("effectiveDate"))
    except (TypeError, ValueError):
        return "effectiveDate must be a date such as 2026-12-30."
    salary = pay.get("annualSalary")
    if isinstance(salary, bool) or not isinstance(salary, (int, float)) or salary <= 0:
        return "compensation.annualSalary must be a number above zero."
    return None


def receive_change(data):
    error = check(data)
    if error:
        transaction = data.get("transactionId") if isinstance(data, dict) else None
        return problem(400, "INVALID_REQUEST", error, transaction)
    transaction = data["transactionId"]
    if transaction in processed:            # a repeat must never be applied twice
        earlier, answer = processed[transaction]
        if earlier == data:
            return 200, {**answer, "message": "Already processed. Nothing changed."}
        return problem(409, "DUPLICATE_TRANSACTION",
                       "This transactionId was already used with different data.", transaction)
    job = data["assignment"]
    codes = json.loads(MAP_FILE.read_text(encoding="utf-8-sig"))   # read each time: no restart after a fix
    if job["jobId"] not in codes:
        return problem(422, "MISSING_JOB_MAPPING",
                       f"No payroll job code is mapped to {job['jobId']}.", transaction)
    record = {"employeeId": data["employeeId"], "propertyId": job["propertyId"],
              "jobId": job["jobId"], "payrollJobCode": codes[job["jobId"]],
              "workState": job["workState"], "annualSalary": data["compensation"]["annualSalary"],
              "effectiveDate": data["effectiveDate"]}
    employees[data["employeeId"]] = record
    answer = {"status": "Success", "transactionId": transaction,
              "message": "Change accepted by payroll.", "payrollRecord": record}
    processed[transaction] = (data, answer)
    return 200, answer


class PayrollAPI(BaseHTTPRequestHandler):
    def reply(self, status, body):
        content = json.dumps(body, indent=2).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def do_GET(self):
        path = self.path.rstrip("/")
        found = re.fullmatch(r"/api/v1/employees/(\w+)", path)
        if path == "/health":
            self.reply(200, {"status": "Running", "system": "Simulated payroll"})
        elif found and found[1] in employees:
            self.reply(200, employees[found[1]])
        else:
            self.reply(*problem(404, "NOT_FOUND", "Payroll has not accepted a change for this employee."
                                if found else "No such address."))

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        if self.path.rstrip("/") != "/api/v1/employee-changes":
            return self.reply(*problem(404, "NOT_FOUND", "No such address."))
        try:
            data = json.loads(body)
        except ValueError:
            return self.reply(*problem(400, "INVALID_JSON", "The body is not valid JSON."))
        self.reply(*receive_change(data))

    def log_message(self, text, *values):
        print(f"{datetime.now():%H:%M:%S}  {text % values}")


if __name__ == "__main__":
    create_map()
    print(f"Simulated payroll API is running at http://localhost:{PORT}  (Ctrl + C to stop)")
    try:
        ThreadingHTTPServer(("127.0.0.1", PORT), PayrollAPI).serve_forever()
    except KeyboardInterrupt:
        print("Stopped.")
