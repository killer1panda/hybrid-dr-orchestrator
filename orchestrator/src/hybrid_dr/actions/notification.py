"""AWS SNS Notification Action for Hybrid DR Orchestrator.

Student: Saharsh Kumar (SAP ID: 500119028)
Course: Cloud-Based Major Project Deployment (Assignment 2)
"""

from __future__ import annotations

import json
import logging
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from typing import Any

logger = logging.getLogger("hybrid_dr.actions.notification")


@dataclass
class DRNotificationPayload:
    """Standardized event payload for DR lifecycle notifications."""

    event_type: str
    previous_state: str
    current_state: str
    timestamp_utc: str
    source_site: str
    target_site: str
    details: dict[str, Any]
    sla_impact: dict[str, Any]
    author: str = "Saharsh Kumar (SAP ID: 500119028)"


class SNSNotificationAction:
    """Action that publishes DR transition and alert events to AWS SNS."""

    def __init__(
        self,
        topic_arn: str = "arn:aws:sns:ap-southeast-2:758579869433:hybrid-dr-alerts",
        region: str = "ap-southeast-2",
        dry_run: bool = True,
    ) -> None:
        self.topic_arn = topic_arn
        self.region = region
        self.dry_run = dry_run
        self._client: Any = None

    def _get_boto_client(self) -> Any:
        if self._client is None and not self.dry_run:
            import boto3

            self._client = boto3.client("sns", region_name=self.region)
        return self._client

    def notify_transition(
        self,
        event_type: str,
        previous_state: str,
        current_state: str,
        details: dict[str, Any] | None = None,
    ) -> dict[str, Any]:
        """Dispatch state transition event to SNS."""
        payload = DRNotificationPayload(
            event_type=event_type,
            previous_state=previous_state,
            current_state=current_state,
            timestamp_utc=datetime.now(timezone.utc).isoformat(),
            source_site="onprem",
            target_site="aws",
            details=details or {},
            sla_impact={
                "rto_target_sec": 900,
                "rpo_budget_sec": 300,
                "standing_cost_usd": 0.00,
            },
        )
        msg_str = json.dumps(asdict(payload), indent=2)
        subject = f"[HYBRID-DR ALERT] {event_type} -> {current_state}"[:100]

        if self.dry_run:
            logger.info("[DRY-RUN] SNS Alert to %s:\n%s", self.topic_arn, msg_str)
            return {
                "status": "simulated",
                "message_id": f"sim-{int(datetime.now(timezone.utc).timestamp())}",
                "topic_arn": self.topic_arn,
                "payload": asdict(payload),
            }

        client = self._get_boto_client()
        res = client.publish(
            TopicArn=self.topic_arn,
            Subject=subject,
            Message=msg_str,
            MessageAttributes={
                "EventType": {"DataType": "String", "StringValue": event_type},
                "CurrentState": {"DataType": "String", "StringValue": current_state},
            },
        )
        logger.info("Published SNS alert: %s", res.get("MessageId"))
        return {
            "status": "published",
            "message_id": res.get("MessageId"),
            "topic_arn": self.topic_arn,
            "payload": asdict(payload),
        }
