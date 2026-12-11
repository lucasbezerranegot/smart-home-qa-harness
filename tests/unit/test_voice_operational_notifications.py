from unittest.mock import Mock, patch

from smart_home_qa_harness.voice_operational_notifications import (
    VoiceMonkeyOperationalConfig,
    VoiceMonkeyOperationalNotifier,
    deliver_humidifier_voice_notification,
    load_voice_monkey_operational_notifier,
)
from smart_home_qa_harness.webhook_notifier import WebhookError


def _event(status="triggered", required=True, subsystem="humidifier"):
    return {
        "subsystem": subsystem,
        "room": "children-room",
        "alert": {
            "status": status,
            "notification_required": required,
        },
    }


@patch(
    "smart_home_qa_harness.voice_operational_notifications.send_announcement"
)
def test_persistent_humidifier_failure_is_spoken_once(mock_send):
    notifier = VoiceMonkeyOperationalNotifier(
        VoiceMonkeyOperationalConfig("token", "speaker")
    )

    result = deliver_humidifier_voice_notification(
        _event(),
        notifier,
        {"children-room": "quarto das crianças"},
    )

    mock_send.assert_called_once()
    announcement = mock_send.call_args.args[1]
    assert announcement.speaker_device_id == "speaker"
    assert announcement.speech == (
        "Verifique o umidificador no cômodo quarto das crianças."
    )
    assert result["voice_notification_delivery"] == {
        "provider": "voice_monkey",
        "status": "succeeded",
        "error_code": None,
        "retryable": False,
    }


def test_ongoing_failure_and_recovery_do_not_use_voice():
    notifier = Mock()

    ongoing = deliver_humidifier_voice_notification(
        _event(required=False),
        notifier,
        {},
    )
    recovery = deliver_humidifier_voice_notification(
        _event(status="recovered"),
        notifier,
        {},
    )

    notifier.send_humidifier_failure.assert_not_called()
    assert "voice_notification_delivery" not in ongoing
    assert "voice_notification_delivery" not in recovery


def test_other_subsystem_does_not_use_voice():
    notifier = Mock()

    result = deliver_humidifier_voice_notification(
        _event(subsystem="heating"),
        notifier,
        {},
    )

    notifier.send_humidifier_failure.assert_not_called()
    assert "voice_notification_delivery" not in result


@patch(
    "smart_home_qa_harness.voice_operational_notifications.send_announcement"
)
def test_different_rooms_receive_independent_room_wording(mock_send):
    notifier = VoiceMonkeyOperationalNotifier(
        VoiceMonkeyOperationalConfig("token", "speaker")
    )

    for room_id, display_name in (
        ("children-room", "quarto das crianças"),
        ("bedroom", "quarto principal"),
    ):
        event = _event()
        event["room"] = room_id
        deliver_humidifier_voice_notification(
            event,
            notifier,
            {room_id: display_name},
        )

    speeches = [call.args[1].speech for call in mock_send.call_args_list]
    assert speeches == [
        "Verifique o umidificador no cômodo quarto das crianças.",
        "Verifique o umidificador no cômodo quarto principal.",
    ]


def test_known_delivery_failure_is_redacted():
    notifier = Mock()
    notifier.send_humidifier_failure.side_effect = WebhookError(
        "VOICE_MONKEY_THROTTLED",
        "sensitive details",
        True,
    )

    result = deliver_humidifier_voice_notification(
        _event(),
        notifier,
        {"children-room": "quarto das crianças"},
    )

    assert result["voice_notification_delivery"] == {
        "provider": "voice_monkey",
        "status": "failed",
        "error_code": "VOICE_MONKEY_THROTTLED",
        "retryable": True,
    }


def test_unexpected_delivery_failure_is_contained():
    notifier = Mock()
    notifier.send_humidifier_failure.side_effect = RuntimeError("secret")

    result = deliver_humidifier_voice_notification(
        _event(),
        notifier,
        {"children-room": "quarto das crianças"},
    )

    assert result["voice_notification_delivery"]["error_code"] == (
        "VOICE_MONKEY_DELIVERY_FAILED"
    )


def test_loader_is_opt_in_and_validates_shared_configuration():
    assert load_voice_monkey_operational_notifier({}) is None

    invalid = load_voice_monkey_operational_notifier({
        "VOICE_MONKEY_OPERATIONAL_ALERTS_ENABLED": "true",
    })
    valid = load_voice_monkey_operational_notifier({
        "VOICE_MONKEY_OPERATIONAL_ALERTS_ENABLED": "true",
        "VOICE_MONKEY_API_TOKEN": "token",
        "VOICE_MONKEY_SPEAKER_DEVICE_ID": "speaker",
    })

    assert invalid is not None
    assert valid is not None


def test_invalid_enabled_value_fails_as_configuration_error():
    notifier = load_voice_monkey_operational_notifier({
        "VOICE_MONKEY_OPERATIONAL_ALERTS_ENABLED": "sometimes",
    })

    result = deliver_humidifier_voice_notification(
        _event(),
        notifier,
        {"children-room": "quarto das crianças"},
    )

    assert result["voice_notification_delivery"]["error_code"] == (
        "VOICE_MONKEY_CONFIGURATION_INVALID"
    )
