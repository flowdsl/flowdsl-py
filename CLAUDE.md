# FlowDSL — flowdsl-python repo

## What this repo is
The Python SDK for writing FlowDSL nodes and integrating
with the FlowDSL runtime from Python services.
Also provides the official redelay integration module.

## Stack
- Python 3.10+
- FastAPI — node HTTP invocation server
- Pydantic v2 — typed input/output models
- motor — async MongoDB client
- aiokafka — Kafka integration
- PyYAML — FlowDSL YAML parsing
- jsonschema — FlowDSL document validation
- redelay — optional integration (adds FlowDSL module to redelay apps)

## Repo structure
```
flowdsl/
  node/
    base.py           BaseNode class — extend this to write a node
    input.py          NodeInput dataclass
    output.py         NodeOutput dataclass
    context.py        NodeContext — logger, trace, metrics
    server.py         FastAPI server — exposes nodes over HTTP
    registry.py       node registry — auto-discovers BaseNode subclasses
  spec/
    loader.py         load and parse .flowdsl.json / .flowdsl.yaml
    validator.py      validate FlowDSL document against JSON Schema
    models.py         Pydantic models matching flowdsl.schema.json
  runtime/
    client.py         HTTP client for flowdsl-go runtime API
  integrations/
    redelay/
      module.py       RedelayFlowDSLModule — plug into RedelayAPI
      events.py       bridge: AsyncAPI events → FlowDSL entrypoints
      generator.py    auto-generate FlowDSL node stubs from redelay events
examples/
  domain_nodes/       example Go-calling-Python node implementations
  email_nodes/        example email workflow node implementations
tests/
```

## Core classes

### BaseNode — extend this to implement a node
```python
from flowdsl.node import BaseNode, NodeInput, NodeOutput, NodeContext

class RuleFilterNode(BaseNode):
    operation_id = "run_domain_rule_filter"

    async def handle(
        self,
        input: NodeInput,
        ctx: NodeContext
    ) -> NodeOutput:
        payload = input.payload  # dict, validated against input schema
        domain = payload["domain"]

        if self._passes_rules(domain):
            return NodeOutput(
                name="RulePassedDomain",
                payload={"domain": domain, "dropDate": payload["dropDate"]}
            )
        return NodeOutput(
            name="RuleRejectedDomain",
            payload={"domain": domain, "reason": "failed local rules"}
        )

    def _passes_rules(self, domain: str) -> bool:
        return len(domain) <= 20
```

### NodeInput
```python
@dataclass
class NodeInput:
    flow_id: str
    run_id: str
    node_id: str
    operation_id: str
    payload: dict           # validated against input schema
    schema_ref: str         # $ref to input message schema
    trace_id: str
```

### NodeOutput
```python
@dataclass
class NodeOutput:
    name: str               # must match a node output port name
    payload: dict           # will be validated against output schema
    schema_ref: str = ""    # optional override
```

### NodeContext
```python
@dataclass
class NodeContext:
    logger: Logger
    trace_id: str
    flow_id: str
    run_id: str
    metrics: dict           # write custom metrics here
```

## Node HTTP server
Nodes are exposed via FastAPI at POST /nodes/{operation_id}

```python
from flowdsl.node.server import FlowDSLNodeServer
from my_nodes import RuleFilterNode, ScorePreselectNode

server = FlowDSLNodeServer(nodes=[
    RuleFilterNode(),
    ScorePreselectNode(),
])

app = server.build()  # returns FastAPI app
```

## redelay integration
```python
from redelay import RedelayAPI
from flowdsl.integrations.redelay import RedelayFlowDSLModule

app = RedelayAPI(
    modules=[
        RedelayFlowDSLModule(
            spec_path="./flows.flowdsl.json",
            asyncapi_url="/asyncapi.json",
        ),
        # ... other modules
    ]
)
```

The redelay module:
- Serves FlowDSL spec at GET /flowdsl.json
- Exposes node HTTP server at /nodes/{operation_id}
- Bridges redelay AsyncAPI events to FlowDSL entrypoints
- Auto-generates node stubs from existing redelay event handlers

## Pydantic models for FlowDSL spec
All FlowDSL spec constructs have Pydantic models in flowdsl.spec.models:
- FlowDSLDocument
- FlowDefinition
- NodeDefinition
- EdgeDefinition
- DeliveryPolicy
- RetryPolicy
- BatchingConfig
etc.

## Install
```bash
pip install flowdsl
# with redelay integration:
pip install flowdsl[redelay]
```

## Environment variables
```
FLOWDSL_RUNTIME_URL     http://localhost:9000   # go runtime API
FLOWDSL_SPEC_PATH       ./flows.flowdsl.json
FLOWDSL_ASYNCAPI_URL    http://localhost:8000/asyncapi.json
FLOWDSL_NODE_HOST       0.0.0.0
FLOWDSL_NODE_PORT       8001
```

## Relationship to redelay
- redelay is the existing Python/FastAPI event framework
- flowdsl-python adds FlowDSL awareness to redelay apps
- redelay events (defined as Pydantic classes) can auto-map to FlowDSL entrypoints
- flowdsl-python does NOT replace redelay — it extends it

## Do not
- Do not implement delivery/transport logic here — that lives in flowdsl-go
- Do not couple to MongoDB or Kafka directly — use the runtime HTTP API
- Do not make nodes aware of which flow they belong to — the runtime owns that
- Do not break the BaseNode interface — it is the public SDK contract
