# Independent review diagnostics

No backend was contacted. All Flutter HTTP responses are dummy MockClient fixtures. Production/permanent-test source matched all 23 producer execution hashes before and after these runs.

Commands, in order:

```text
flutter test --no-pub --reporter expanded .dart_tool/batch02_review_probe_test.dart
node .dart_tool/batch02_json_review_probe.js
flutter test --no-pub --reporter expanded .dart_tool/batch02_review_probe_test.dart --plain-name 'diagnostic: malformed transfer response is reported as success'
```

All three direct statuses were captured immediately from LASTEXITCODE and retained beside their unfiltered output. Flutter runs used SDK-cache access outside the workspace. First Flutter invocation ran six cases. Then the transfer case and its two imports were added; the filtered second invocation ran that case only. No passing diagnostic means financial acceptance: they assert observed defects.

`review-probe-source.txt` is a post-execution copy of the final seven-case source; it is not claimed as an execution-time hash attestation of the earlier six-case file. Final source SHA-256: `647f422f89ae1c52c545055f7fa926f4cbe99c62cd59f64849d097dbb832f267`. `review-js-numeric-source.txt` is the post-execution numeric script copy, SHA-256 `c82fdc1424ed7feb5e7fd6497a7ceafbe539e4cea8c2227dd743d9e2b3c895a5`. Temporary executable sources were removed after capture; no permanent tests were added or changed.

Local primary-source inspection: installed Dart SDK JS and development-JS `lib/_internal/.../convert_patch.dart:28–43` uses JSON.parse; `lib/core/date_time.dart:304–309` documents date component overflow. Node establishes numeric token loss only; no browser or compiled Flutter Web execution is claimed.
