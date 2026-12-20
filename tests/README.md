# Tests

- `mockfritz.py` – FRITZ!Box simulator (Python 3, no additional packages): web interface on port 8080, TR-064 on 49000, call monitor on 1012 (127.0.0.1 only).
- `FB_Test.au3` – tests of the UDF (AVM calculation examples, end-to-end against the simulator, session cache)
- `Compat_Test.au3` – tests of the compatibility layer with old `_FB_*` calls

Procedure: start `python mockfritz.py`, then run a test script. Result in `C:\fb_test.log` (last line: "RESULT: n passed, m failed"). Restart the simulator before each test run (it remembers states).
