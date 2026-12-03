import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart';

/// Localized prototype copy, separate from the user's generated l10n files.
final class PrototypeL10n {
  PrototypeL10n(BuildContext context)
    : tr = Localizations.localeOf(context).languageCode == 'tr';
  final bool tr;
  String t(String key) => _copy[key]![tr ? 1 : 0];
  String color(EntityId? id) =>
      _copy.containsKey(id?.value) ? t(id!.value) : (id?.value ?? '—');
  String issue(CargoTransferIssue? issue) => t(switch (issue) {
    CargoTransferIssue.cargoPending => 'futurePending',
    CargoTransferIssue.sourceBlocked => 'blocked',
    CargoTransferIssue.storageNotTop => 'notTop',
    CargoTransferIssue.storageFull => 'full',
    CargoTransferIssue.noRetrievalRights => 'noRights',
    CargoTransferIssue.noShipTarget => 'noTarget',
    _ => 'invalid',
  });
  static const _copy = <String, List<String>>{
    'transformationExample': ['GC-14 Transformation', 'GC-14 Dönüşüm'],
    'transformationCombined': ['GC-14 All mechanics', 'GC-14 Tüm mekanikler'],
    'station': ['Transform', 'Dönüştür'],
    'merge': ['Merge', 'Birleştir'],
    'split': ['Split', 'Parçala'],
    'convert': ['Convert', 'Dönüştür'],
    'transformRights': ['rights', 'hak'],
    'transformSelect': ['Select inputs', 'Girdileri seç'],
    'transformPreview': ['Result', 'Sonuç'],
    'transformConfirm': ['Transform', 'Dönüştür'],
    'transformMissing': ['Missing inputs', 'Eksik girdi'],
    'transformNoChoice': [
      'No valid recipe for these inputs.',
      'Bu girdiler için uygun tarif yok.',
    ],

    'balanceExample': ['GC-13 Cargo balance', 'GC-13 Yük dengesi'],
    'balanceCombined': ['GC-13 Combined', 'GC-13 Birleşik'],
    'balanced': ['Balanced', 'Dengeli'],
    'unbalanced': ['Unbalanced', 'Dengesiz'],
    'balanceHeld': ['Departure held: balance', 'Ayrılma bekliyor: denge'],
    'balanceFrontRear': ['Front / rear', 'Ön / arka'],
    'balanceLeftRight': ['Left / right', 'Sol / sağ'],
    'balancePreview': ['After loading', 'Yükleme sonrası'],

    'linkedExample': ['GC-12 • Development', 'GC-12 • Geliştirme'],
    'linkedGroup': ['Linked cargo', 'Bağlı yük'],
    'linkedChoose': ['Choose group targets', 'Grup hedeflerini seç'],
    'linkedBlocked': ['Group blocked.', 'Grup engelli.'],
    'consequenceExample': ['GC-11 • Development', 'GC-11 • Geliştirme'],
    'area': ['Area', 'Alan'],
    'transfer': ['Transfer', 'Aktar'],
    'holding': ['Transfer point cargo', 'Transfer noktasındaki yükler'],
    'normalMove': ['Load / store', 'Yükle / depola'],
    'areaDropInvalid': ['Invalid target.', 'Geçersiz hedef.'],
    'sharedStorage': ['Shared storage', 'Ortak depo'],
    'separateStorage': ['Area storage', 'Alana özel depo'],
    'futureExample': ['GC-10 • Development', 'GC-10 • Geliştirme'],
    'futureDelay': ['Delay', 'Gecikme'],
    'futurePending': ['Pending', 'Bekleyen'],
    'futureTurn': ['Turn', 'Tur'],
    'futureWait': ['Wait one turn', 'Bir tur bekle'],
    'futureNext': ['Wait until next completion', 'Sonraki tamamlanmayı bekle'],
    'futureCancel': ['Cancel pending transfer', 'Bekleyen taşımayı iptal et'],
    'futureReserved': ['reserved', 'rezerve'],
    "arenaTitle": ["Cargo harbor", "Konteyner limanı"],
    "arenaBadge": ["PRO-02", "PRO-02"],
    "simple": ["Simple", "Basit"],
    "medium": ["Medium", "Orta"],
    "hard": ["Hard", "Zor"],
    "dragHint": ["Hold and drag to a ship", "Basılı tut, gemiye sürükle"],
    "chooseCargo": ["Select cargo", "Yük seç"],
    "depotShort": ["Storage", "Depo"],
    "overview": ["Arena overview", "Arena genel görünümü"],
    "zoomIn": ["Zoom in", "Yakınlaştır"],
    "zoomOut": ["Zoom out", "Uzaklaştır"],
    "changeLevel": ["Development examples", "Geliştirme örnekleri"],
    "classic": ["PRO-01 harbor", "PRO-01 limanı"],
    "helpDrag": [
      "Hold cargo to drag. Pinch or use + / − to zoom. Tap cargo for selection.",
      "Yükü basılı tutup sürükle. Yakınlaşmak için iki parmak veya + / − kullan. Dokunarak da seçebilirsin.",
    ],
    "shipRetrievalHint": [
      "Hold the ship to retrieve its last load; tap to select any load.",
      "Son yükü geri taşımak için gemiyi basılı tut; başka yük seçmek için dokun.",
    ],
    "dragInvalid": [
      "Cargo returned; no move used.",
      "Yük yerine döndü; hamle harcanmadı.",
    ],

    'ship': ['Ship', 'Gemi'],
    "title": ["Practice Harbor", "Deneme Limanı"],
    "dev": ["DEVELOPMENT LEVEL • 01", "GELİŞTİRME BÖLÜMÜ • 01"],
    "description": [
      "A playable test harbor. No progress or rewards are saved.",
      "Oynanabilir test limanı. İlerleme veya ödül kaydedilmez.",
    ],
    "play": ["Enter the harbor", "Limana gir"],
    "moves": ["Moves left", "Kalan hamle"],
    "shipped": ["Shipped", "Gönderilen"],
    "remaining": ["Remaining", "Kalan"],
    "undo": ["Undo", "Geri al"],
    "pause": ["Pause", "Duraklat"],
    "resume": ["Resume", "Devam et"],
    "restart": ["Restart", "Yeniden başlat"],
    "menu": ["Main menu", "Ana menü"],
    "paused": ["Harbor paused", "Liman duraklatıldı"],
    "restartTitle": ["Start a new session?", "Yeni oturum başlatılsın mı?"],
    "restartBody": [
      "This test session will be replaced. No progress is saved.",
      "Bu test oturumu değiştirilecek. İlerleme kaydedilmez.",
    ],
    "cancel": ["Cancel", "İptal"],
    "confirm": ["Confirm", "Onayla"],
    "choose": ["Choose a ship", "Gemi seç"],
    "depot": ["Temporary storage", "Geçici depo"],
    "storeTitle": [
      "Move to temporary storage?",
      "Geçici depoya gönderilsin mi?",
    ],
    "storeBody": [
      "No current ship accepts this cargo. Only the last stored cargo can leave storage.",
      "Mevcut gemiler bu yükü kabul etmiyor. Depodan yalnız en son yük çıkarılabilir.",
    ],
    "blocked": [
      "This cargo is blocked. Move its covering container first.",
      "Bu yük engellenmiş. Önce üzerindeki konteyneri taşı.",
    ],
    "notTop": [
      "Only the last stored container can move.",
      "Depodan yalnız en son konteyner taşınabilir.",
    ],
    "full": [
      "Storage cannot fit this cargo.",
      "Depoda bu yük için yeterli yer yok.",
    ],
    "noTarget": [
      "No current ship can accept this cargo.",
      "Bu yükü kabul edebilen gemi yok.",
    ],
    "noRights": [
      "No ship retrievals remain.",
      "Gemiden geri taşıma hakkı kalmadı.",
    ],
    "invalid": [
      "This move is unavailable. No move was used.",
      "Bu işlem yapılamıyor. Hamle harcanmadı.",
    ],
    "stale": [
      "The harbor changed. Select the cargo again.",
      "Liman değişti. Yükü yeniden seç.",
    ],
    "barrier": [
      "A departed ship cannot be brought back.",
      "Ayrılmış bir gemi geri getirilemez.",
    ],
    "won": ["Harbor complete!", "Liman tamamlandı!"],
    "lost": ["This session has ended", "Bu oturum sona erdi"],
    "noMoves": [
      "No legal moves or recovery options remain.",
      "Yasal hamle veya kurtarma seçeneği kalmadı.",
    ],
    "limit": ["The move allowance is exhausted.", "Hamle hakkı tükendi."],
    "used": ["Moves used", "Kullanılan hamle"],
    "departed": ["Ships departed", "Ayrılan gemi"],
    "recovery": [
      "Progress is blocked. Undo is still available.",
      "İlerleme durdu. Geri alma hâlâ kullanılabilir.",
    ],
    "incomplete": [
      "Evaluation is pending. This prototype does not invent missing game rules.",
      "Değerlendirme belirsiz. Prototip eksik oyun kurallarını varsaymaz.",
    ],
    "queue": ["Next ships • FIFO", "Sıradaki gemiler • FIFO"],
    "queueEmpty": ["No ships waiting", "Bekleyen gemi yok"],
    "accepts": ["Accepts", "Kabul"],
    "capacity": ["Capacity", "Kapasite"],
    "weight": ["Weight", "Ağırlık"],
    "wagon": ["Wagon", "Vagon"],
    "manifest": ["Cargo on this ship", "Gemideki yükler"],
    "retrieve": ["Move cargo to storage", "Yükü depoya geri taşı"],
    "shipEmpty": ["This ship has no cargo yet.", "Bu gemide henüz yük yok."],
    "waiting": ["Wagons waiting", "Bekleyen vagon"],
    "arenaHint": [
      "Tap a container. A lock marks its direct blocker. Scroll to explore the quay.",
      "Konteynere dokun. Kilit, doğrudan engeli gösterir. Rıhtımı keşfetmek için kaydır.",
    ],
    "red": ["Coral", "Mercan"],
    "blue": ["Blue", "Mavi"],
    "gold": ["Gold", "Altın"],
    "teal": ["Teal", "Turkuaz"],
    "emptyDock": ["Empty loading point", "Boş yükleme noktası"],
    "undoLeft": ["Undo rights", "Geri alma hakkı"],
    "retrievals": ["Ship retrievals", "Geri taşıma hakkı"],
  };
}
