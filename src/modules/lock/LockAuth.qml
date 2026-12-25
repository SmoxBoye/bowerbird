import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import qs.config

Scope {
    id: root

    signal authenticated()
    signal graceUnlocked()

    readonly property string username: Quickshell.env("USER") || "user"

    // Shared across all monitor surfaces so moving cursor between monitors never drops typed input
    property string password: ""
    property bool authenticating: false
    property string statusMessage: ""
    property bool isError: false
    property int failedAttempts: 0
    property int shakeToken: 0
    property bool capsLockOn: false

    // Grace period state (used for idle locks via --grace)
    property bool graceActive: false
    property int graceRemainingSec: 0
    property double _graceEndMs: 0
    property double _lockStartedMs: 0

    property string _pendingPassword: ""
    property bool _responseSent: false

    function beginLock(withGrace) {
        reset();
        _lockStartedMs = Date.now();
        refreshCapsLock();

        const secs = Math.max(0, Config.lock.graceSeconds);
        if (withGrace && secs > 0) {
            graceActive = true;
            graceRemainingSec = secs;
            _graceEndMs = _lockStartedMs + secs * 1000;
            graceTickTimer.start();
        }
    }

    function reset() {
        graceTickTimer.stop();
        errorClearTimer.stop();
        if (pam.active)
            pam.abort();
        password = "";
        _pendingPassword = "";
        _responseSent = false;
        authenticating = false;
        statusMessage = "";
        isError = false;
        failedAttempts = 0;
        graceActive = false;
        graceRemainingSec = 0;
    }

    function tryGraceUnlock() {
        if (!graceActive || authenticating)
            return false;
        const now = Date.now();
        // Ignore tiny residual input in the first 350ms after lock engages
        if (now - _lockStartedMs < 350)
            return false;
        if (now > _graceEndMs) {
            graceActive = false;
            graceRemainingSec = 0;
            graceTickTimer.stop();
            return false;
        }
        graceActive = false;
        graceRemainingSec = 0;
        graceTickTimer.stop();
        graceUnlocked();
        return true;
    }

    function cancelGrace() {
        if (!graceActive)
            return;
        graceActive = false;
        graceRemainingSec = 0;
        graceTickTimer.stop();
    }

    function submit() {
        if (authenticating)
            return;
        if (Config.lock.ignoreEmptyInput && password.length === 0)
            return;

        cancelGrace();
        errorClearTimer.stop();

        _pendingPassword = password;
        _responseSent = false;
        password = "";
        authenticating = true;
        isError = false;
        statusMessage = "Verifying…";

        if (pam.active)
            pam.abort();

        const started = pam.start();
        if (!started) {
            _pendingPassword = "";
            authenticating = false;
            isError = true;
            statusMessage = "Could not start PAM (" + pam.config + ")";
            shakeToken++;
            errorClearTimer.restart();
        }
    }

    function clearInput() {
        if (!authenticating)
            password = "";
    }

    function refreshCapsLock() {
        if (!capsProc.running)
            capsProc.running = true;
    }

    PamContext {
        id: pam
        config: Config.lock.pamService || "login"
        user: root.username

        onResponseRequiredChanged: {
            if (pam.responseRequired && !root._responseSent) {
                const secret = root._pendingPassword;
                root._pendingPassword = "";
                root._responseSent = true;
                pam.respond(secret);
            }
        }

        onCompleted: result => {
            root._pendingPassword = "";
            root._responseSent = false;
            root.authenticating = false;

            if (result === PamResult.Success) {
                root.isError = false;
                root.statusMessage = "";
                root.failedAttempts = 0;
                root.authenticated();
                return;
            }

            root.failedAttempts++;
            root.isError = true;
            root.shakeToken++;
            if (result === PamResult.MaxTries)
                root.statusMessage = "Too many failed attempts";
            else if (pam.message && pam.message.length > 0 && pam.messageIsError)
                root.statusMessage = pam.message;
            else
                root.statusMessage = "Incorrect password";
            errorClearTimer.restart();
        }

        onError: err => {
            root._pendingPassword = "";
            root._responseSent = false;
            root.authenticating = false;
            root.isError = true;
            root.shakeToken++;
            root.statusMessage = "Authentication error (" + PamError.toString(err) + ")";
            errorClearTimer.restart();
        }
    }

    Timer {
        id: graceTickTimer
        interval: 250
        repeat: true
        onTriggered: {
            const remMs = root._graceEndMs - Date.now();
            if (remMs <= 0) {
                root.graceActive = false;
                root.graceRemainingSec = 0;
                stop();
            } else {
                root.graceRemainingSec = Math.ceil(remMs / 1000);
            }
        }
    }

    Timer {
        id: errorClearTimer
        interval: 3500
        repeat: false
        onTriggered: {
            if (!root.authenticating) {
                root.isError = false;
                root.statusMessage = "";
            }
        }
    }

    Process {
        id: capsProc
        command: ["sh", "-c", "cat /sys/class/leds/*::capslock/brightness 2>/dev/null | grep -q 1 && echo 1 || echo 0"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.capsLockOn = text.trim() === "1";
            }
        }
    }
}
