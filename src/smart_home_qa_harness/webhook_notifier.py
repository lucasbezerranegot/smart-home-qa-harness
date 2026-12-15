"""Voice Monkey v3 announcements for resident-facing Alexa speech."""

from dataclasses import dataclass

import requests

from smart_home_qa_harness.decision_engine import WindowAction


WEBHOOK_TIMEOUT_SECONDS = 3
VOICE_MONKEY_ANNOUNCE_URL = "https://api-v3.voicemonkey.io/announce"
DEFAULT_ANNOUNCEMENT_LANGUAGE = "pt-BR"


class WebhookError(Exception):
    def __init__(self, code: str, message: str, retryable: bool):
        super().__init__(message)
        self.message = message
        self.code = code
        self.retryable = retryable


@dataclass(frozen=True)
class VoiceAnnouncement:
    """Validated speech routed to one Voice Monkey Speaker."""

    speaker_device_id: str
    speech: str
    language: str = DEFAULT_ANNOUNCEMENT_LANGUAGE


def send_announcement(api_token: str, announcement: VoiceAnnouncement) -> None:
    """Send one dynamic announcement through Voice Monkey v3."""

    _validate_nonempty(api_token, "API token")
    if not isinstance(announcement, VoiceAnnouncement):
        raise _invalid("Announcement is invalid")
    _validate_nonempty(announcement.speaker_device_id, "Speaker device ID")
    _validate_nonempty(announcement.speech, "Speech")
    _validate_nonempty(announcement.language, "Language")

    try:
        response = requests.post(
            VOICE_MONKEY_ANNOUNCE_URL,
            json={
                "token": api_token,
                "device": announcement.speaker_device_id,
                "speech": announcement.speech,
                "language": announcement.language,
            },
            timeout=WEBHOOK_TIMEOUT_SECONDS,
        )
        response.raise_for_status()
    except requests.exceptions.Timeout as error:
        raise WebhookError(
            "VOICE_MONKEY_TIMEOUT",
            "Voice Monkey took too long to respond",
            True,
        ) from error
    except requests.exceptions.ConnectionError as error:
        raise WebhookError(
            "VOICE_MONKEY_CONNECTION_ERROR",
            "Voice Monkey connection failed",
            True,
        ) from error
    except requests.exceptions.HTTPError as error:
        status_code = error.response.status_code
        provider_error = _provider_error(error.response)
        if status_code == 429 and provider_error == "MONTHLY_QUOTA_EXCEEDED":
            code, retryable = "VOICE_MONKEY_MONTHLY_QUOTA_EXCEEDED", False
        elif status_code == 429:
            code, retryable = "VOICE_MONKEY_THROTTLED", True
        else:
            code, retryable = "VOICE_MONKEY_HTTP_ERROR", status_code >= 500
        raise WebhookError(code, "Voice Monkey delivery failed", retryable) from error


def send_window_announcement(
    api_token: str,
    action: WindowAction,
    speaker_device_id: str,
) -> None:
    """Translate the existing window decision into Portuguese speech."""

    if not isinstance(action, WindowAction):
        raise _invalid("Action is invalid or not a WindowAction")
    if action is WindowAction.NO_ACTION:
        return

    speech = {
        WindowAction.OPEN_WINDOWS: "Abra as janelas para ventilar a casa.",
        WindowAction.CLOSE_WINDOWS: (
            "Feche as janelas para manter a temperatura confortável."
        ),
    }[action]
    send_announcement(
        api_token,
        VoiceAnnouncement(speaker_device_id=speaker_device_id, speech=speech),
    )


def _validate_nonempty(value: object, label: str) -> None:
    if not isinstance(value, str) or not value.strip():
        raise _invalid(f"{label} is invalid or empty")


def _invalid(message: str) -> WebhookError:
    return WebhookError("INVALID_WEBHOOK_INPUT", message, False)


def _provider_error(response: requests.Response) -> str | None:
    try:
        body = response.json()
    except ValueError:
        return None
    value = body.get("error") if isinstance(body, dict) else None
    return value if isinstance(value, str) else None
