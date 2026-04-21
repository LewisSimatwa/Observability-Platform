import http from "k6/http";
import { sleep } from "k6";

export const options = {
  stages: [
    { duration: "1m", target: 20 },   // ramp up
    { duration: "5m", target: 20 },   // steady load
    { duration: "1m", target: 50 },   // spike
    { duration: "2m", target: 50 },
    { duration: "1m", target: 0 },    // ramp down
  ],
};

const BASE = __ENV.APP_URL || "http://sample-app.apps.svc.cluster.local";

export default function () {
  const r = Math.random();
  if (r < 0.7) {
    http.get(`${BASE}/`);
  } else if (r < 0.9) {
    http.get(`${BASE}/slow`);
  } else {
    // 10% of requests go to the error endpoint — triggers SLO alert
    http.get(`${BASE}/error`);
  }
  sleep(0.5);
}