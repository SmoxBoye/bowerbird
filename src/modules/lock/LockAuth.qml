import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import qs.config

Scope {
    id: root

    signal authenticated()
    signal graceUnlocked()

    readonly property string username: Quickshell.env("USER") || Quickshell.env("LOGNAME") || "user"

    // Shared across all monitor surfaces so moving cursor between monitors never drops typed input
    property string password: ""
    property bool authenticating: false
    property string statusMessage: ""
    property bool isError: false
    property int failedAttempts: 0
    property int shakeToken: 0
    property bool capsLockOn: false

    // Grace period state (used for idle locks via --grace)
    // Tracked with monotonic timer ticks rather than wall-clock Date.now() so NTP jumps can't extend grace
    property bool graceActive: false
    property int graceRemainingSec: 0
    property int _graceElapsedMs: 0
    property int _graceTotalMs: 0

    property string _pendingPassword: ""
    property bool _responseSent: false
    property bool _hadPamError: false

    function beginLock(withGrace) {
        reset();
        refreshCapsLock();

        const secs = Math.max(0, Config.lock.graceSeconds);
        if (withGrace && secs > 0) {
            graceActive = true;
            graceRemainingSec = secs;
            _graceElapsedMs = 0;
            _graceTotalMs = secs * 1000;
            graceTickTimer.start();
        }
    }

    function reset() {
        graceTickTimer.stop();
        errorClearTimer.stop();
        pamTimeoutTimer.stop();
        authenticating = false;
        if (pam.active)
            pam.abort();
        password = "";
        _pendingPassword = "";
        _responseSent = false;
        _hadPamError = false;
        statusMessage = "";
        isError = false;
        failedAttempts = 0;
        graceActive = false;
        graceRemainingSec = 0;
        _graceElapsedMs = 0;
        _graceTotalMs = 0;
    }

    function cancelVerification() {
        if (!authenticating)
            return;
        pamTimeoutTimer.stop();
        authenticating = false;
        _pendingPassword = "";
        _responseSent = false;
        _hadPamError = false;
        if (pam.active)
            pam.abort();
        isError = false;
        statusMessage = "Cancelled";
        errorClearTimer.restart();
    }

    function tryGraceUnlock() {
        if (!graceActive || authenticating)
            return false;
        // Ignore tiny residual input in the first ~350ms after lock engages
        if (_graceElapsedMs < 350)
            return false;
        if (_graceElapsedMs >= _graceTotalMs) {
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

        if (pam.active) {
            authenticating = false;
            pam.abort();
        }

        _pendingPassword = password;
        _responseSent = false;
        _hadPamError = false;
        password = "";
        authenticating = true;
        isError = false;
        statusMessage = "Verifying…";

        const started = pam.start();
        if (!started) {
            _pendingPassword = "";
            authenticating = false;
            isError = true;
            statusMessage = "Could not start PAM (" + pam.config + ")";
            shakeToken++;
            errorClearTimer.restart();
            return;
        }
        pamTimeoutTimer.restart();
    }

    function clearInput() {
        if (authenticating)
            cancelVerification();
        else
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
            if (!root.authenticating)
                return;
            if (pam.responseRequired && !root._responseSent) {
                const secret = root._pendingPassword;
                root._pendingPassword = "";
                root._responseSent = true;
                pam.respond(secret);
            } else if (pam.responseRequired && root._responseSent) {
                // Unexpected extra PAM challenge (e.g. 2FA/OTP) cannot be answered here; abort cleanly
                pamTimeoutTimer.stop();
                root.authenticating = false;
                root._pendingPassword = "";
                root._responseSent = false;
                if (pam.active)
                    pam.abort();
                root.isError = true;
                root.shakeToken++;
                root.statusMessage = pam.message || "Additional PAM prompt unsupported";
                errorClearTimer.restart();
            }
        }

        onCompleted: result => {
            if (!root.authenticating)
                return;
            pamTimeoutTimer.stop();
            root._pendingPassword = "";
            root._responseSent = false;
            root.authenticating = false;

            if (result === PamResult.Success) {
                root._hadPamError = false;
                root.isError = false;
                root.statusMessage = "";
                root.failedAttempts = 0;
                root.authenticated();
                return;
            }

            // If onError already reported this failure, avoid overwriting message or double-shaking
            if (root._hadPamError) {
                root._hadPamError = false;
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
            if (!root.authenticating)
                return;
            pamTimeoutTimer.stop();
            root._pendingPassword = "";
            root._responseSent = false;
            root._hadPamError = true;
            root.authenticating = false;
            root.isError = true;
            root.shakeToken++;
            root.statusMessage = "Authentication error (" + PamError.toString(err) + ")";
            errorClearTimer.restart();
        }
    }

    Timer {
        id: pamTimeoutTimer
        interval: 15000
        repeat: false
        onTriggered: {
            if (root.authenticating) {
                root.authenticating = false;
                root._pendingPassword = "";
                root._responseSent = false;
                if (pam.active)
                    pam.abort();
                root.isError = true;
                root.shakeToken++;
                root.statusMessage = "Authentication timed out — try again";
                errorClearTimer.restart();
            }
        }
    }

    Timer {
        id: graceTickTimer
        interval: 100
        repeat: true
        onTriggered: {
            root._graceElapsedMs += interval;
            const remMs = root._graceTotalMs - root._graceElapsedMs;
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
