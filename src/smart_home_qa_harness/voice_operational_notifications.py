"""Selective Alexa delivery for actionable operational transitions."""

from collections.abc import Mapping
from dataclasses import dataclass
from typing import Any

from smart_home_qa_harness.webhook_notifier import (
    VoiceAnnouncement,
    WebhookError,
    send_announcement,
)


@dataclass(frozen=True)
class VoiceMonkeyOperationalConfig:
    api_token: str
    speaker_device_id: str


class VoiceMonkeyOperationalNotifier:
    """Speak one persistent humidifier failure without owning alert state."""

    def __init__(
        self,
        config: VoiceMonkeyOperationalConfig | None,
        configuration_error_code: str | None = None,
    ):
        self._config = config
        self._configuration_error_code = configuration_error_code

    def send_humidifier_failure(
        self,
        event: Mapping[str, Any],
        room_display_names: Mapping[str, str],
    ) -> None:
        if self._config is None:
            raise WebhookError(
                self._configuration_error_code
                or "VOICE_MONKEY_CONFIGURATION_INVALID",
                "Voice Monkey configuration is invalid",
                False,
            )
        room_id = str(event.get("room", ""))
        display_name = room_display_names.get(room_id, room_id).strip()
        if not display_name:
            raise WebhookError(
                "VOICE_MONKEY_ROOM_UNKNOWN",
                "Room display name is unavailable",
                False,
            )
        send_announcement(
            self._config.api_token,
            VoiceAnnouncement(
                speaker_device_id=self._config.speaker_device_id,
                speech=f"Verifique o umidificador no cômodo {display_name}.",
            ),
        )


def load_voice_monkey_operational_notifier(
    environ: Mapping[str, str],
) -> VoiceMonkeyOperationalNotifier | None:
    enabled = environ.get(
        "VOICE_MONKEY_OPERATIONAL_ALERTS_ENABLED",
        "false",
    ).strip().lower()
    if enabled == "false" or not enabled:
        return None
    if enabled != "true":
        return VoiceMonkeyOperationalNotifier(
            None,
            "VOICE_MONKEY_CONFIGURATION_INVALID",
        )

    config = VoiceMonkeyOperationalConfig(
        api_token=environ.get("VOICE_MONKEY_API_TOKEN", "").strip(),
        speaker_device_id=environ.get(
            "VOICE_MONKEY_SPEAKER_DEVICE_ID",
            "",
        ).strip(),
    )
    if not config.api_token or not config.speaker_device_id:
        return VoiceMonkeyOperationalNotifier(
            None,
            "VOICE_MONKEY_CONFIGURATION_INVALID",
        )
    return VoiceMonkeyOperationalNotifier(config)


def deliver_humidifier_voice_notification(
    event: Mapping[str, Any],
    notifier: VoiceMonkeyOperationalNotifier | None,
    room_display_names: Mapping[str, str],
) -> dict[str, Any]:
    """Attach a redacted result only for persistent humidifier failures."""

    result = dict(event)
    alert = event.get("alert")
    eligible = bool(
        notifier is not None
        and event.get("subsystem") == "humidifier"
        and isinstance(alert, Mapping)
        and alert.get("status") == "triggered"
        and alert.get("notification_required") is True
    )
    if not eligible:
        return result

    try:
        notifier.send_humidifier_failure(event, room_display_names)
    except WebhookError as error:
        delivery = _delivery("failed", error.code, error.retryable)
    except Exception:
        delivery = _delivery(
            "failed",
            "VOICE_MONKEY_DELIVERY_FAILED",
            False,
        )
    else:
        delivery = _delivery("succeeded")
    result["voice_notification_delivery"] = delivery
    return result


def _delivery(
    status: str,
    error_code: str | None = None,
    retryable: bool = False,
) -> dict[str, str | bool | None]:
    return {
        "provider": "voice_monkey",
        "status": status,
        "error_code": error_code,
        "retryable": retryable,
    }
