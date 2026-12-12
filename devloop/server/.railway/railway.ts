import { defineRailway, github, project, service } from "railway/iac";
// This repository manages only its own resources in the environment. Other
// repositories export their own partial name.
// See https://docs.railway.com/infrastructure-as-code#multi-repo-projects
export const partial = "server";
// Replaces railway.json (Config as Code stops being read on 2026-12-01).
// Variables stay in the Railway dashboard: IaC never reads or writes them.
export default defineRailway(() => {
  const server = service("server", {
    source: github("vitor-92/autogaming", { branch: "master", checkSuites: false, rootDirectory: "/devloop/server" }),
    build: { buildEnvironment: "V3", builder: "RAILPACK", watchPatterns: ["/devloop/server/**"] },
    start: "npm start",
    healthcheck: "/health",
    healthcheckTimeout: 60,
    replicas: { "us-east4-eqdc4a": 1 },
    deploy: { restartPolicyType: "ON_FAILURE", restartPolicyMaxRetries: 5, limitOverride: { containers: { cpu: 2, memoryBytes: 3000000000 } } },
    domains: ["api.pilotblox.com"],
  });

  return project("pilotblox", {
    variables: { managed: false },
    resources: [server],
  });
});
