# Outage restoration with a durable agent

A storm brings down a power line and Elena's home goes dark. A durable agent built in Choreo Integrator locates the
fault, plans the switching, updates Elena, dispatches a crew and waits for the crew's report, across a shift change
and a restart. Re-energising the line is the one step it cannot take alone: the control-room operator signs in with
Thunder and approves it in the control room, a page of the utility's own built on the Workflow Management API. The
Integration Control Plane (ICP) shows every run and its trace, with sign-in through Thunder too.

Illustrative scenario. Synthetic data.

## What runs

| Service | What it is | Address |
|---|---|---|
| `grid` | The utility's systems, simulated (outage management, switching, customer messages, crew dispatch), and the demo screens | http://localhost:8090 |
| `integration` | `outage_restoration`, built in Choreo Integrator: the `outageAgent` durable agent and the `/outages` HTTP service | http://localhost:9090 |
| `thunder` | Thunder, the identity provider: sign-in for the control room and ICP | https://localhost:8095 |
| `icp` | Integration Control Plane 2.1.0: runs and traces | https://localhost:9446 (Sign in with SSO, or admin / admin) |
| `temporal` | The durable workflow runtime | localhost:7233 |
| `mysql` | ICP and Temporal data | localhost:3306 |

The screens:

- http://localhost:8090/customer: Elena's phone. Report the power cut and read the updates.
- http://localhost:8090/crew: the field crew's tablet. See the job and send the crew report.
- http://localhost:8090/: the control room. The network, every step the agent took, and the operator's approvals.
  Sign in as `sam@example.com` / `demo12345` (the Operator group in Thunder).

Thunder and ICP use the demo's own TLS certificate: accept it in the browser on first visit to
https://localhost:8095 and https://localhost:9446.

## How it fits together

- The phone and the crew tablet call the integration's HTTP service (`/outages`).
- The control room signs the operator in with Thunder (OIDC, PKCE) and calls the Workflow Management API with the
  access token: `GET review-activities?status=PENDING` lists the approvals the user may decide, and `POST
  review-activities/{taskId}/proceed` or `/reject` records the decision. `grid` passes the token on in
  `X-JWT-Assertion`; the API validates it against Thunder's keys and reads the roles from the `groups` claim, so
  Thunder's `Operator` group is the role `restoreLine` asks for (`config/integration.toml`).
- ICP signs people in with Thunder (`icp/deployment.toml`); Thunder's `Operator` group maps to ICP's `Operator` role
  (`db/06-icp-sso.sql`).
- `scripts/token.sh sam@example.com` prints the operator's access token, for trying the API with curl.

## The agent

`integration/outage_restoration` holds the integration as Choreo Integrator writes it.

- Tools (activities): `assessFault`, `planSwitching`, `notifyCustomer`, `dispatchCrew`, and `restoreLine`, which waits
  for a Human Approval from the `Operator` role. If `dispatchCrew` fails, its retry policy hands the call to the
  `Operator` role, who runs it again or lets it fail.
- Data event: `crewReport`, the crew's report from the field, received once per outage.
- Result: `OutageResult`, a status and a reason.
- HTTP service: `POST /outages` starts the agent and returns its workflow ID; `POST /outages/{workflowId}/crew-report`
  sends the crew's report to the waiting agent.

The activities call the simulated systems in `grid` (`gridUrl`).

## Run it

1. Give the agent its model. In Choreo Integrator, configure the default model provider, then copy the
   `[ballerina.ai.wso2ProviderConfig]` section it writes into `config/ai-provider.toml` (see
   `config/ai-provider.example.toml`). The access token expires; refresh it before a demo.
2. Start the stack:

   ```sh
   docker compose up -d --build
   ```

   The first start takes a few minutes: ICP and Temporal create their databases.
3. Open the three screens and ICP. In ICP, the `Operator` role is also given to the Super Admins group (admin).

## The demo

1. On Elena's phone, report the power cut. The agent starts: the control room shows the fault located, the switching
   planned, Elena told (with her case number) and Crew 7 dispatched. The agent then waits for the crew.
2. Optional: restart the platform while it waits: `scripts/restart.sh`. Nothing is lost.
3. On the crew tablet, send "Line is clear".
4. In the control room, sign in as Sam. The approval for `restoreLine` shows the arguments the agent proposes:
   approve it. (ICP's Human Tasks shows the same approval.)
5. The feeder goes live, Elena reads that power is back, and ICP shows the completed run with its result and trace.

`scripts/reset.sh` clears the screens between runs.

To show a failure, open the control room with `?systems` (for example `http://localhost:8090/?systems`) and take the
Workforce system down before Elena reports. `dispatchCrew` fails, and a "Crew dispatch failed" review waits in the
control room with the error and the arguments. Bring the system back, then choose Retry: the agent runs the call again
and the crew is dispatched. Fail tells the agent the call failed instead.

## Build it yourself

Create the project in Choreo Integrator and follow the files in `integration/outage_restoration`: the types, the
`gridClient` connection, the five activities, the durable agent with its tools, data event and approval, and the HTTP
service. Then enable ICP monitoring and the Workflow Management API (both on the integration's overview; the second
adds the `ballerina/workflow.management.rest` import). To run it from the Integrator against this stack, start
everything but the integration (`docker compose up -d --scale integration=0`), point the screens at it
(`INTEGRATION_URL=http://host.docker.internal:9090 MANAGEMENT_URL=http://host.docker.internal:8234 docker compose up -d
grid`) and put `config/integration.toml`'s values in the project's `Config.toml`, with `gridUrl =
"http://localhost:8090"`, `url = "localhost:7233"` and `jwksUrl = "http://localhost:8090/oidc/jwks"`. To report to
the stack's ICP, add a `[wso2.icp.runtime.bridge]` section with `serverUrl = "https://localhost:9445"`, `project =
"outage"`, `integration = "outage_restoration"`, `environment = "dev"`, `runtimeHostUrl = "http://host.docker.internal"`
and `secret` set to the stack's integration secret (`docker run --rm --entrypoint cat -v outage-demo_icp-secrets:/s
outage-demo-icp-seed /s/outage.secret`). The Integrator's own ICP server stays off, so answer **Run Anyway** when Run
asks about it.

For a quick test with no stack at all but `grid`: run it from the Integrator in memory with the Integrator's own ICP,
start an outage with `curl -X POST localhost:9090/outages -H 'Content-Type: application/json' -d '{"caseId":
"O-6001", "customerId": "CUS-1042", "customerName": "Elena", "address": "18 Mill Road, Riverside"}'`, send the crew
report with `curl -X POST localhost:9090/outages/<workflowId>/crew-report -H 'Content-Type: application/json' -d
'{"crewId": "Crew 7", "lineClear": true, "notes": "Line is clear"}'`, and approve in that ICP's Human Tasks (give
the `Operator` role to Super Admins first).
