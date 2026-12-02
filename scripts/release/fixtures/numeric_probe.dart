import '../../../frontend/lib/core/utils/exact_json.dart';
import '../../../frontend/lib/core/utils/vnd_amount.dart';

// Tiny dart2js/Node probe, using the production validators. The full Chrome
// financial suites remain separate and their incomplete run is not hidden.
void main() {
  var count = 0;
  void check(bool condition, String name) {
    if (!condition) throw StateError(name);
    count++;
  }
  for (final token in [
    '40000.0','1e3','9007199254740990.5','9007199254740993',
    '-9007199254740993','1e309'
  ]) {
    check(ExactJson.decode(token) is InexactJsonNumber, 'Preserve token $token');
  }
  for (final token in ['0','1','40000','9007199254740991']) {
    check(ExactJson.decode(token) is int, 'Exact integer $token');
  }
  for (final text in ['1.5','-1','40k','1e3','9007199254740992']) {
    check(!VndAmount.parse(text).isValid, 'Reject manual $text');
  }
  check(VndAmount.parse('9007199254740991').value == 9007199254740991, 'max safe');
  final data = ExactJson.decode('{"id":9007199254740993,"text":"40000.0"}') as Map;
  check(data['id'] is InexactJsonNumber && data['text']=='40000.0', 'No string rewrite');
  print('Compiled JavaScript numeric checks passed: $count');
}
