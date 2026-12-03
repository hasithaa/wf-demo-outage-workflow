# Outage restoration with a durable agent

A storm brings down a power line and Elena's home goes dark. A durable agent built in Choreo Integrator locates the
fault, plans the switching, updates Elena, dispatches a crew and waits for the crew's report, across a shift change
and a restart. Re-energising the line is the one step it cannot take alone: a control-room operator approves it in
the Integration Control Plane (ICP).

Illustrative scenario. Synthetic data.

## What runs

| Service | What it is | Address |
|---|---|---|
| `grid` | The utility's systems, simulated (outage management, switching, customer messages, crew dispatch), and the demo screens | http://localhost:8090 |
| `integration` | `outage_restoration`, built in Choreo Integrator: the `outageAgent` durable agent and the `/outages` HTTP service | http://localhost:9090 |
| `icp` | Integration Control Plane 2.1.0: runs, traces and the operator's approval | https://localhost:9446 (admin / admin) |
| `temporal` | The durable workflow runtime | localhost:7233 |
| `mysql` | ICP and Temporal data | localhost:3306 |

The screens:

- http://localhost:8090/customer: Elena's phone. Report the power cut and read the updates.
- http://localhost:8090/crew: the field crew's tablet. See the job and send the crew report.
- http://localhost:8090/: the control room. The network, and every step the agent took.

## The agent

`integration/outage_restoration` holds the integration as Choreo Integrator writes it.

- Tools (activities): `assessFault`, `planSwitching`, `notifyCustomer`, `dispatchCrew`, and `restoreLine`, which waits
  for a Human Approval from the `Operator` role.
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
3. Open the three screens and ICP. In ICP, the `Operator` role is already given to the Super Admins group (admin).

## The demo

1. On Elena's phone, report the power cut. The agent starts: the control room shows the fault located, the switching
   planned, Elena told (with her case number) and Crew 7 dispatched. The agent then waits for the crew.
2. Optional: restart the platform while it waits: `scripts/restart.sh`. Nothing is lost.
3. On the crew tablet, send "Line is clear".
4. In ICP, under Human Tasks, open the approval for `restoreLine`: the arguments the agent proposes. Proceed.
5. The feeder goes live, Elena reads that power is back, and ICP shows the completed run with its result and trace.

`scripts/reset.sh` clears the screens between runs.

## Build it yourself

Create the project in Choreo Integrator and follow the files in `integration/outage_restoration`: the types, the
`gridClient` connection, the five activities, the durable agent with its tools, data event and approval, and the HTTP
service. Then enable ICP monitoring. To run it from the Integrator against this stack, start everything but the
integration (`docker compose up -d --scale integration=0`) and put `config/integration.toml`'s values in the
project's `Config.toml`, with `gridUrl = "http://localhost:8090"` and `url = "localhost:7233"`.
