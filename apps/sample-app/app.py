import time
import random
import logging
import json
from flask import Flask, Response, request
from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST

# Structured JSON logging
class JSONFormatter(logging.Formatter):
    def format(self, record):
        return json.dumps({
            "level": record.levelname.lower(),
            "msg": record.getMessage(),
            "method": getattr(record, "method", None),
            "status_code": getattr(record, "status_code", None),
            "path": getattr(record, "path", None),
            "duration_ms": getattr(record, "duration_ms", None),
        })

logging.basicConfig(level=logging.INFO)
for handler in logging.root.handlers:
    handler.setFormatter(JSONFormatter())

logger = logging.getLogger(__name__)

app = Flask(__name__)

REQUEST_COUNT = Counter(
    "http_requests_total",
    "Total HTTP requests",
    ["method", "status", "path"]
)
REQUEST_LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency",
    ["method", "path"],
    buckets=[0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5]
)

@app.before_request
def start_timer():
    request._start = time.time()

@app.after_request
def record_metrics(response):
    duration = time.time() - request._start
    REQUEST_COUNT.labels(
        method=request.method,
        status=response.status_code,
        path=request.path
    ).inc()
    REQUEST_LATENCY.labels(
        method=request.method,
        path=request.path
    ).observe(duration)

    level = "error" if response.status_code >= 500 else "info"
    log_fn = logger.error if level == "error" else logger.info
    log_fn(
        "request",
        extra={
            "method": request.method,
            "status_code": response.status_code,
            "path": request.path,
            "duration_ms": round(duration * 1000, 2),
        }
    )
    return response

@app.route("/")
def index():
    time.sleep(random.uniform(0.01, 0.1))
    return {"status": "ok"}

@app.route("/slow")
def slow():
    time.sleep(random.uniform(0.5, 2.0))
    return {"status": "slow response"}

@app.route("/error")
def error():
    # ~30% chance of a 500 — useful for triggering SLO alerts
    if random.random() < 0.3:
        return {"error": "internal error"}, 500
    return {"status": "ok"}

@app.route("/metrics")
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)