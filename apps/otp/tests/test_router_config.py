import json
import re
from pathlib import Path

HERE = Path(__file__).parent.parent
CONFIG = json.loads((HERE / "router-config.json").read_text())
RELAY = "${MIRADOR_RELAY_URL}/tm"
TOKEN_HEADER = {"x-relay-token": "${MIRADOR_RELAY_TOKEN}"}


def updater(kind):
    found = [u for u in CONFIG.get("updaters", []) if u["type"] == kind]
    assert len(found) == 1
    return found[0]


def test_keeps_the_server_and_routing_defaults():
    assert CONFIG["server"] == {"apiProcessingTimeout": "10s"}
    assert CONFIG["routingDefaults"] == {"locale": "es"}


def test_applies_transmilenio_trip_updates_through_the_relay_every_30s_propagating_the_delay():
    assert updater("stop-time-updater") == {
        "type": "stop-time-updater",
        "feedId": "tm",
        "url": f"{RELAY}/tripupdates.pb",
        "headers": TOKEN_HEADER,
        "frequency": "30s",
        "forwardsDelayPropagationType": "default",
        "backwardsDelayPropagationType": "required-no-data",
    }


def test_applies_transmilenio_alerts():
    assert updater("real-time-alerts") == {
        "type": "real-time-alerts",
        "feedId": "tm",
        "url": f"{RELAY}/alerts.pb",
        "headers": TOKEN_HEADER,
        "frequency": "30s",
    }


def test_loads_transmilenio_vehicle_positions_with_their_next_stop():
    assert updater("vehicle-positions") == {
        "type": "vehicle-positions",
        "feedId": "tm",
        "url": f"{RELAY}/positions.pb",
        "headers": TOKEN_HEADER,
        "frequency": "30s",
        "features": ["position", "stop-position"],
    }


def test_reads_the_relay_url_and_token_only_from_the_environment():
    text = (HERE / "router-config.json").read_text()
    assert "gtfs.transmilenio.gov.co" not in text
    assert sorted(set(re.findall(r"\$\{([.\w]+)}", text))) == [
        "MIRADOR_RELAY_TOKEN",
        "MIRADOR_RELAY_URL",
    ]


def test_the_graph_build_does_not_read_the_router_config():
    stages = (HERE / "Dockerfile").read_text().split("\nFROM ")
    graph = next(s for s in stages if " AS graph" in s.splitlines()[0])
    final = stages[-1]
    assert "router-config.json" not in graph
    assert "COPY router-config.json /var/opentripplanner/" in final
