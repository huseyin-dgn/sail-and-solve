import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('credit debit duplicates insufficient funds and safe reversal', () {
    var w = PlayerWallet(profileId: 'p');
    w = w.post(
      id: 'earn',
      source: 'fixture',
      amount: 100,
      credit: true,
      version: 1,
    );
    w = w.post(
      id: 'spend',
      source: 'fixture',
      amount: 40,
      credit: false,
      version: 1,
      reversible: true,
    );
    expect(w.balance, 60);
    expect(
      identical(
        w.post(
          id: 'spend',
          source: 'fixture',
          amount: 40,
          credit: false,
          version: 1,
        ),
        w,
      ),
      isTrue,
    );
    expect(
      () => w.post(
        id: 'bad',
        source: 'fixture',
        amount: 61,
        credit: false,
        version: 1,
      ),
      throwsStateError,
    );
    w = w.reverse('spend', 'refund');
    expect(w.balance, 100);
    expect(() => w.reverse('spend', 'refund2'), throwsStateError);
    expect(() => w.reverse('earn', 'invalid'), throwsStateError);
    expect(
      PlayerWallet.fromJson(jsonDecode(jsonEncode(w.toJson())) as Map).balance,
      100,
    );
    final corrupt = jsonDecode(jsonEncode(w.toJson())) as Map;
    final receipts = corrupt['receipts'] as List;
    final spend = receipts[1] as Map, refund = receipts[2] as Map;
    refund['before'] = 100;
    refund['after'] = 140;
    spend['before'] = 140;
    spend['after'] = 100;
    corrupt['receipts'] = [receipts[0], refund, spend];
    expect(() => PlayerWallet.fromJson(corrupt), throwsArgumentError);
  });
  test(
    'numeric limits policy mismatches and paid effects cannot be reversed',
    () {
      final w = PlayerWallet(profileId: 'p');
      expect(
        () =>
            w.post(id: 'n', source: 's', amount: -1, credit: true, version: 1),
        throwsArgumentError,
      );
      expect(
        () =>
            w.post(id: 'n', source: 's', amount: 10, credit: true, version: 2),
        throwsStateError,
      );
      expect(
        () => w.post(
          id: 'n',
          source: 's',
          amount: 11,
          credit: true,
          version: 1,
          maximum: 10,
        ),
        throwsStateError,
      );
      final credited = w.post(
        id: 'n',
        source: 's',
        amount: 10,
        credit: true,
        version: 1,
      );
      final paid = credited.post(
        id: 'p',
        source: 'service',
        amount: 5,
        credit: false,
        version: 1,
      );
      expect(() => paid.reverse('p', 'r'), throwsStateError);
    },
  );
}
