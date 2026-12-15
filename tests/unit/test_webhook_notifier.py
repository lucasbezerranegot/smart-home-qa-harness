import json

import pytest
import requests
import responses

from smart_home_qa_harness.decision_engine import WindowAction
from smart_home_qa_harness.webhook_notifier import (
    VOICE_MONKEY_ANNOUNCE_URL,
    VoiceAnnouncement,
    WebhookError,
    send_announcement,
    send_window_announcement,
)


@responses.activate
@pytest.mark.parametrize(
    "action, expected_speech",
    [
        (
            WindowAction.OPEN_WINDOWS,
            "Abra as janelas para ventilar a casa.",
        ),
        (
            WindowAction.CLOSE_WINDOWS,
            "Feche as janelas para manter a temperatura confortável.",
        ),
    ],
)
def test_sends_dynamic_window_announcement(action, expected_speech):
    responses.add(responses.POST, VOICE_MONKEY_ANNOUNCE_URL, status=200)

    send_window_announcement(
        api_token="fake-token",
        action=action,
        speaker_device_id="living-room-speaker",
    )

    assert len(responses.calls) == 1
    assert json.loads(responses.calls[0].request.body) == {
        "token": "fake-token",
        "device": "living-room-speaker",
        "speech": expected_speech,
        "language": "pt-BR",
    }


@responses.activate
def test_no_action_does_not_send_announcement():
    send_window_announcement(
        api_token="fake-token",
        action=WindowAction.NO_ACTION,
        speaker_device_id="living-room-speaker",
    )

    assert len(responses.calls) == 0


@responses.activate
def test_generic_announcement_supports_room_specific_speech():
    responses.add(responses.POST, VOICE_MONKEY_ANNOUNCE_URL, status=200)

    send_announcement(
        "fake-token",
        VoiceAnnouncement(
            speaker_device_id="children-room-speaker",
            speech="Verifique o umidificador do quarto das crianças.",
        ),
    )

    payload = json.loads(responses.calls[0].request.body)
    assert payload["device"] == "children-room-speaker"
    assert payload["speech"] == (
        "Verifique o umidificador do quarto das crianças."
    )


@responses.activate
@pytest.mark.parametrize(
    "exception, expected_code",
    [
        (requests.exceptions.Timeout(), "VOICE_MONKEY_TIMEOUT"),
        (
            requests.exceptions.ConnectionError(),
            "VOICE_MONKEY_CONNECTION_ERROR",
        ),
    ],
)
def test_transport_failures_are_retryable(exception, expected_code):
    responses.add(
        responses.POST,
        VOICE_MONKEY_ANNOUNCE_URL,
        body=exception,
    )

    with pytest.raises(WebhookError) as captured:
        send_window_announcement(
            "fake-token",
            WindowAction.OPEN_WINDOWS,
            "living-room-speaker",
        )

    assert captured.value.code == expected_code
    assert captured.value.retryable is True


@responses.activate
@pytest.mark.parametrize(
    "status, body, expected_code, retryable",
    [
        (500, {"error": "ALEXA_TRIGGER_FAILED"}, "VOICE_MONKEY_HTTP_ERROR", True),
        (400, {"error": "MISSING_DEVICE"}, "VOICE_MONKEY_HTTP_ERROR", False),
        (429, {"error": "THROTTLED"}, "VOICE_MONKEY_THROTTLED", True),
        (
            429,
            {"error": "MONTHLY_QUOTA_EXCEEDED"},
            "VOICE_MONKEY_MONTHLY_QUOTA_EXCEEDED",
            False,
        ),
    ],
)
def test_http_failures_have_stable_redacted_codes(
    status,
    body,
    expected_code,
    retryable,
):
    responses.add(
        responses.POST,
        VOICE_MONKEY_ANNOUNCE_URL,
        status=status,
        json=body,
    )

    with pytest.raises(WebhookError) as captured:
        send_window_announcement(
            "fake-token",
            WindowAction.OPEN_WINDOWS,
            "living-room-speaker",
        )

    assert captured.value.code == expected_code
    assert captured.value.retryable is retryable
    assert "fake-token" not in captured.value.message
    assert "living-room-speaker" not in captured.value.message


@pytest.mark.parametrize(
    "token, announcement",
    [
        ("", VoiceAnnouncement("speaker", "speech")),
        ("token", VoiceAnnouncement("", "speech")),
        ("token", VoiceAnnouncement("speaker", "")),
        ("token", VoiceAnnouncement("speaker", "speech", "")),
        ("token", object()),
    ],
)
def test_invalid_announcement_inputs_are_rejected(token, announcement):
    with pytest.raises(WebhookError) as captured:
        send_announcement(token, announcement)

    assert captured.value.code == "INVALID_WEBHOOK_INPUT"
    assert captured.value.retryable is False


def test_invalid_window_action_is_rejected():
    with pytest.raises(WebhookError) as captured:
        send_window_announcement("token", "OPEN_WINDOWS", "speaker")

    assert captured.value.code == "INVALID_WEBHOOK_INPUT"
