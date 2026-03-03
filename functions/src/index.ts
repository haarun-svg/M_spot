import { onRequest } from "firebase-functions/v2/https";

export const health = onRequest((_req, res) => {
  res.status(200).json({
    service: "mspot-functions",
    status: "ok"
  });
});
