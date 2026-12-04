import '../modes/game_mode.dart';
import '../rules/game_engine.dart';
import 'xp.dart';

enum CurrencyOperation { credit, debit, reversal }

final class CurrencyReceipt {
  const CurrencyReceipt(
    this.id,
    this.profileId,
    this.source,
    this.amount,
    this.credit,
    this.before,
    this.after,
    this.policyVersion, {
    this.reversible = false,
    this.reversalOf,
  });
  final String id, profileId, source;
  final int amount, before, after, policyVersion;
  final bool credit, reversible;
  final String? reversalOf;
  CurrencyOperation get operation => reversalOf != null
      ? CurrencyOperation.reversal
      : credit
      ? CurrencyOperation.credit
      : CurrencyOperation.debit;
  Map<String, Object?> toJson() => {
    'id': id,
    'profile': profileId,
    'source': source,
    'amount': amount,
    'credit': credit,
    'before': before,
    'after': after,
    'policy': policyVersion,
    'reversible': reversible,
    'reversalOf': reversalOf,
  };
  factory CurrencyReceipt.fromJson(Map m) {
    if (m['credit'] is! bool || m['reversible'] is! bool)
      throw ArgumentError('Receipt flags');
    return CurrencyReceipt(
      progressionId(m['id']),
      progressionId(m['profile']),
      progressionId(m['source']),
      progressionNumber(m['amount']),
      m['credit'] as bool,
      progressionNumber(m['before']),
      progressionNumber(m['after']),
      progressionNumber(m['policy']),
      reversible: m['reversible'] as bool,
      reversalOf: m['reversalOf'] == null
          ? null
          : progressionId(m['reversalOf']),
    );
  }
}

/// Bounded, non-evicting receipts: exceeding the explicit cap rejects new
/// transactions rather than forgetting an identity and allowing a replay.
final class PlayerWallet {
  PlayerWallet({
    required this.profileId,
    this.balance = 0,
    this.earned = 0,
    this.spent = 0,
    this.policyVersion = 1,
    Map<String, CurrencyReceipt> receipts = const {},
  }) : receipts = Map.unmodifiable(receipts) {
    progressionId(profileId);
    progressionNumber(balance);
    progressionNumber(earned);
    progressionNumber(spent);
    if (earned < spent ||
        earned - spent != balance ||
        policyVersion <= 0 ||
        this.receipts.length > 4096) {
      throw ArgumentError('Invalid wallet');
    }
  }
  static const currencyId = 'harbor-credit';
  final String profileId;
  final int balance, earned, spent, policyVersion;
  final Map<String, CurrencyReceipt> receipts;
  PlayerWallet post({
    required String id,
    required String source,
    required int amount,
    required bool credit,
    required int version,
    int maximum = progressionMaximum,
    bool reversible = false,
    String? reversalOf,
  }) {
    progressionId(id);
    progressionId(source);
    progressionNumber(amount);
    progressionNumber(maximum);
    final duplicate = receipts[id];
    if (duplicate != null) {
      if (duplicate.source != source ||
          duplicate.amount != amount ||
          duplicate.credit != credit ||
          duplicate.policyVersion != version ||
          duplicate.reversalOf != reversalOf)
        throw StateError('Conflicting currency transaction');
      return this;
    }
    if (version != policyVersion || amount == 0 || receipts.length >= 4096)
      throw StateError('Wallet policy/receipt limit');
    if (!credit && balance < amount) throw StateError('Insufficient balance');
    if (reversalOf != null) {
      final original = receipts[reversalOf];
      if (original == null ||
          !original.reversible ||
          original.reversalOf != null ||
          original.amount != amount ||
          original.credit == credit ||
          receipts.values.any((r) => r.reversalOf == reversalOf))
        throw StateError('Invalid reversal');
    }
    if (credit && (balance > maximum || amount > maximum - balance))
      throw StateError('Wallet balance limit');
    final after = credit
        ? progressionAdd(balance, amount, maximum)
        : balance - amount;
    return PlayerWallet(
      profileId: profileId,
      balance: after,
      earned: credit ? progressionAdd(earned, amount) : earned,
      spent: credit ? spent : progressionAdd(spent, amount),
      policyVersion: version,
      receipts: {
        ...receipts,
        id: CurrencyReceipt(
          id,
          profileId,
          source,
          amount,
          credit,
          balance,
          after,
          version,
          reversible: reversible,
          reversalOf: reversalOf,
        ),
      },
    );
  }

  PlayerWallet reverse(String originalId, String transactionId) {
    final original = receipts[originalId];
    if (original == null) throw StateError('Missing original transaction');
    return post(
      id: transactionId,
      source: 'reversal',
      amount: original.amount,
      credit: !original.credit,
      version: policyVersion,
      reversalOf: originalId,
    );
  }

  Map<String, Object?> toJson() => {
    'profile': profileId,
    'balance': balance,
    'earned': earned,
    'spent': spent,
    'policy': policyVersion,
    'receipts': receipts.values.map((r) => r.toJson()).toList(),
  };
  factory PlayerWallet.fromJson(Map m) {
    final list = m['receipts'];
    if (list is! List || list.length > 4096)
      throw ArgumentError('Wallet receipts');
    final receipts = <String, CurrencyReceipt>{};
    for (final value in list) {
      final r = CurrencyReceipt.fromJson(value as Map);
      if (r.profileId != m['profile'] ||
          receipts.containsKey(r.id) ||
          r.amount == 0 ||
          r.after !=
              (r.credit
                  ? progressionAdd(r.before, r.amount)
                  : r.before - r.amount)) {
        throw ArgumentError('Invalid receipt');
      }
      receipts[r.id] = r;
    }
    var credits = 0, debits = 0;
    final reversed = <String>{}, seen = <String>{};
    int? last;
    for (final r in receipts.values) {
      if (last != null && r.before != last)
        throw ArgumentError('Discontinuous wallet receipts');
      last = r.after;
      if (r.credit) {
        credits = progressionAdd(credits, r.amount);
      } else {
        debits = progressionAdd(debits, r.amount);
      }
      if (r.reversalOf != null) {
        final original = receipts[r.reversalOf];
        if (original == null ||
            !seen.contains(original.id) ||
            !original.reversible ||
            original.reversalOf != null ||
            original.amount != r.amount ||
            original.credit == r.credit ||
            !reversed.add(original.id))
          throw ArgumentError('Corrupt reversal');
      }
      seen.add(r.id);
    }
    if (credits > progressionNumber(m['earned']) ||
        debits != m['spent'] ||
        (last != null && last != m['balance']))
      throw ArgumentError('Wallet totals mismatch');
    return PlayerWallet(
      profileId: progressionId(m['profile']),
      balance: progressionNumber(m['balance']),
      earned: progressionNumber(m['earned']),
      spent: progressionNumber(m['spent']),
      policyVersion: progressionNumber(m['policy']),
      receipts: receipts,
    );
  }
}

final class EconomyService {
  EconomyService({
    required this.id,
    required this.price,
    required this.kind,
    required Iterable<GameMode> modes,
    required this.purchaseLimit,
    this.enabled = false,
  }) : modes = Set.unmodifiable(modes) {
    progressionId(id);
    progressionNumber(price);
    progressionNumber(purchaseLimit);
    if (purchaseLimit == 0 || this.modes.isEmpty)
      throw ArgumentError('Invalid service');
  }
  final String id;
  final int price, purchaseLimit;
  final AssistanceKind kind;
  final Set<GameMode> modes;
  final bool enabled;
}
