import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart';

/// Localized prototype copy, separate from the user's generated l10n files.
final class PrototypeL10n {
  PrototypeL10n(BuildContext context)
    : tr = Localizations.localeOf(context).languageCode == 'tr';
  final bool tr;
  ({String mechanic, String title, String body}) contextualLesson(
    String id, {
    bool selected = false,
  }) {
    final mechanic = (tr
        ? const [
            'Yük seçimi',
            'Yükleme',
            'Katmanlar',
            'Gemi dengesi',
            'Ortak depo',
            'Alan aktarımı',
            'Bağlı yükler',
            'Bekleyen hareket',
            'Geri alma',
            'Bölüm hedefi',
          ]
        : const [
            'Cargo selection',
            'Loading',
            'Layers',
            'Ship balance',
            'Shared depot',
            'Area transfer',
            'Linked cargo',
            'Pending move',
            'Undo',
            'Level goal',
          ])[int.parse(id.substring(1)) - 1];
    final action = (tr
        ? {
            'T01': (
              'Yüke dokun',
              'Vurgulanan yükü seç. Yük seç listesini de kullanabilirsin.',
            ),
            'T02': (
              selected ? 'Gemiye dokun' : 'Yükü seç',
              selected
                  ? 'Seçtiğin yükü uygun gemiye gönder.'
                  : 'Vurgulanan yükü seç; uygun tek hedefe doğrudan gidebilir.',
            ),
            'T03': (
              'Üst yükü taşı',
              'Alttaki yükü açmak için vurgulanan engeli kaldır.',
            ),
            'T04': (
              selected ? 'Dengeyi koru' : 'Yükü seç',
              'Uygun geminin A/B ağırlıklarını kontrol et.',
            ),
            'T05': (
              selected ? 'Depoya dokun' : 'Yükü seç',
              selected
                  ? 'Ortak depoya taşı; istenen onayı ver.'
                  : 'Bu yükü geçici olarak depoya taşıyabilirsin.',
            ),
            'T06': (
              selected ? 'Yükü aktar' : 'Yükü seç',
              selected
                  ? 'Yeşil Aktar okuna dokun.'
                  : 'Alanlar arasında aktarılabilen yükü seç.',
            ),
            'T07': (
              selected ? 'Grubu taşı' : 'Grubu seç',
              'Bağlı yükler birlikte gider. Uygun dağılımı tamamla.',
            ),
            'T08': (
              'Bekle’ye dokun',
              'Bir tur ilerlet. Yük kendi bekleme süresi bitince ulaşır.',
            ),
            'T09': (
              'Hamleyi geri al',
              'Son uygun hamleyi geri döndür; hakkın sınırlıdır.',
            ),
            'T10': (
              'Hedefi tamamla',
              'Gemi hedeflerini bitir. Hamle, süre ve açık yolları gözet.',
            ),
          }
        : {
            'T01': (
              'Tap the cargo',
              'Select the highlighted load. Select cargo also works.',
            ),
            'T02': (
              selected ? 'Tap the ship' : 'Select the load',
              selected ? 'Send your selected load to an eligible ship.' : 'Select the highlighted load; a single eligible route may send it directly.',
            ),
            'T03': (
              'Move the top load',
              'Move the highlighted blocker to uncover the load below.',
            ),
            'T04': (
              selected ? 'Keep the balance' : 'Select the load',
              'Check the eligible ship’s A/B weights.',
            ),
            'T05': (
              selected ? 'Tap the depot' : 'Select the load',
              selected
                  ? 'Move to the shared depot; confirm when asked.'
                  : 'You can hold this load in the shared depot.',
            ),
            'T06': (
              selected ? 'Transfer the load' : 'Select the load',
              selected
                  ? 'Tap the green Transfer arrow.'
                  : 'Select the load that can move between areas.',
            ),
            'T07': (
              selected ? 'Move the group' : 'Select the group',
              'Linked loads move together. Complete an eligible distribution.',
            ),
            'T08': (
              'Tap Wait',
              'Advance one turn. Cargo arrives when its own delay ends.',
            ),
            'T09': (
              'Undo the move',
              'Reverse the last eligible move; rights are limited.',
            ),
            'T10': (
              'Complete the goal',
              'Meet the ship goals. Watch moves, time and legal routes.',
            ),
          })[id]!;
    return (mechanic: mechanic, title: action.$1, body: action.$2);
  }

  String get tutorialSkipHint => tr ? 'Bu öğreticiyi atla' : 'Skip this lesson';
  String get tutorialCloseHint =>
      tr ? 'Bu oyun için öğreticileri kapat' : 'Close tutorials for this game';

  String get tutorialSkip => tr ? 'Geç' : 'Skip';
  String get tutorialClose => tr ? 'Kapat' : 'Close';
  String get tutorialReplay =>
      tr ? 'Sonraki uygun oyunda göster' : 'Show in the next eligible game';
  String get tutorialSaveError => tr
      ? 'Eğitim ilerlemesi kaydedilemedi.'
      : 'Tutorial progress could not be saved.';
  String get tutorialRetry => tr ? 'Yeniden dene' : 'Retry';
  String outcomeReason(GameOutcomeReason reason) => switch (reason) {
    GameOutcomeReason.irrecoverableShipBalance =>
      tr
          ? 'Geminin yük dengesi artık düzeltilemiyor.'
          : 'The ship’s cargo balance can no longer be repaired.',
    GameOutcomeReason.remainingCargoUnshippable =>
      tr
          ? 'Kalan yüklerle hedef tamamlanamıyor.'
          : 'The remaining cargo cannot complete the goal.',
    GameOutcomeReason.timeLimitReached => t('journeyTimeExpired'),
    GameOutcomeReason.moveLimitReached => t('limit'),
    _ => t('noMoves'),
  };
  String assistance(AssistanceKind kind) => (tr
      ? const [
          'İpucu',
          'Geri al',
          'Depoyu büyüt',
          'Geri taşıma hakkı',
          'Kontrol noktasına dön',
          'İlave hamle',
          'İlave süre',
        ]
      : const [
          'Hint',
          'Undo',
          'Expand depot',
          'Retrieval right',
          'Restore checkpoint',
          'Extra moves',
          'Extra time',
        ])[kind.index];
  String t(String key) => _copy[key]![tr ? 1 : 0];
  String arenaDifficulty(String key) => t(switch (key) {
    'normal' || 'simple' => 'arenaNormal',
    'narrow' => 'arenaNarrow',
    'dense' => 'arenaDense',
    'tactical' => 'arenaTactical',
    'hard' => 'hard',
    'medium' => 'medium',
    _ => 'arenaChallenge',
  });
  String color(EntityId? id) => switch (id?.value) {
    'physical-advanced-v1/red' => tr ? 'Kırmızı' : 'Red',
    'physical-advanced-v1/blue' => t('blue'),
    'physical-advanced-v1/gold' => t('gold'),
    'physical-advanced-v1/raw-red' => tr ? 'Ham kırmızı' : 'Raw red',
    'physical-advanced-v1/raw-blue' => tr ? 'Ham mavi' : 'Raw blue',
    'physical-advanced-v1/raw-gold' => tr ? 'Ham altın' : 'Raw gold',
    _ => _copy.containsKey(id?.value) ? t(id!.value) : (id?.value ?? '—'),
  };
  String issue(CargoTransferIssue? issue) => t(switch (issue) {
    CargoTransferIssue.cargoPending => 'futurePending',
    CargoTransferIssue.sourceBlocked => 'blocked',
    CargoTransferIssue.storageNotTop => 'notTop',
    CargoTransferIssue.storageFull => 'full',
    CargoTransferIssue.noRetrievalRights => 'noRights',
    CargoTransferIssue.linkedCargoNotRetrievable => 'linkedRetrievalDenied',
    CargoTransferIssue.areaAccessDenied ||
    CargoTransferIssue.areaSourceMismatch ||
    CargoTransferIssue.areaRequired => 'retrievalAreaDenied',
    CargoTransferIssue.storagePending => 'retrievalStoragePending',
    CargoTransferIssue.cargoShipped ||
    CargoTransferIssue.sourceInactive => 'retrievalInactive',
    CargoTransferIssue.noShipTarget => 'noTarget',
    _ => 'invalid',
  });
  static const _copy = <String, List<String>>{
    'linkedRetrievalDenied': [
      'This load belongs to a linked group. These rules do not allow individual retrieval from the ship.',
      'Bu yük bağlı grubun parçası. Mevcut kurallar gemiden tek tek çıkarmaya izin vermiyor.',
    ],
    'retrievalAreaDenied': [
      'The ship cannot be accessed from the active area. Choose its permitted area.',
      'Gemiye aktif alandan erişilemiyor. İzin verilen alanını seç.',
    ],
    'retrievalStoragePending': [
      'Storage is reserved by a pending operation.',
      'Depo bekleyen işlem tarafından ayrılmış.',
    ],
    'retrievalInactive': [
      'This ship has departed or is no longer active.',
      'Bu gemi ayrılmış veya artık aktif değil.',
    ],
    'journeyRegionRoute': ['Level Route', 'Bölüm Rotası'],
    'journeyOpenRegionRoute': ['Open route', 'Rotayı aç'],
    'journeyStartVoyage': ['Start the voyage', 'Yolculuğa başla'],
    'journeyMapSource': [
      'Natural Earth · NGA WPI · Offline geographic illustration',
      'Natural Earth · NGA WPI · Çevrimdışı coğrafi gösterim',
    ],
    'endlessAvailable': [
      'A local development run with save and resume.',
      'Kaydetme ve devam etme destekli yerel geliştirme oturumu.',
    ],
    'arenaChallenge': ['Challenge level', 'Bulmaca bölümü'],
    'arenaNormal': ['Normal arena', 'Normal arena'],
    'arenaNarrow': ['Narrow arena', 'Dar arena'],
    'arenaDense': ['Dense arena', 'Yoğun arena'],
    'arenaTactical': ['Tactical challenge', 'Taktiksel bulmaca'],
    'tapHint': [
      'Tap a load: one matching ship sends immediately; choose a ship if several match.',
      'Yüke dokun: tek uygun gemi varsa yük gider; birden fazlaysa gemiyi seç.',
    ],
    'journeyProfileChanged': [
      'Profile changed. Return to level selection.',
      'Profil değişti. Bölüm seçimine dönün.',
    ],
    'journeyCheckpoint': ['Create checkpoint', 'Kontrol noktası oluştur'],
    'journeyRestore': ['Restore checkpoint', 'Kontrol noktasına dön'],
    'journeySettings': ['Settings', 'Ayarlar'],
    'journeyDescription': [
      'A development campaign. Completed levels are saved on this device.',
      'Geliştirme kampanyası. Tamamlanan bölümler bu cihazda kaydedilir.',
    ],
    'journeyDevelopment': ['Development campaign', 'Geliştirme kampanyası'],
    'journeyPortFoundations': ['Training harbor', 'Eğitim limanı'],
    'journeyPortMechanics': ['Mechanics harbor', 'Mekanikler limanı'],
    'journeyPhysicalPortPractice': ['Route workshop', 'Aktarım atölyesi'],
    'journeyPhysicalPortCombined': ['Combined cargo', 'Birleşik yükler'],
    'journeyPhysicalPortExpert': ['Expert harbor', 'Uzman limanı'],
    'journeyPhysicalPortDense': ['Dense freight harbor', 'Yoğun yük limanı'],
    'journeyPhysicalRoute': ['Route challenge', 'Aktarım görevi'],
    'journeyPhysicalTransform': ['Transformation challenge', 'Dönüşüm görevi'],
    'journeyPhysicalCombined': ['Combined challenge', 'Birleşik görev'],
    'journeyPhysicalAllSix': ['Six-mechanic challenge', 'Altı mekanikli görev'],
    'journeyLevel0': ['First loading', 'İlk yükleme'],
    'journeyLevel1': ['Dense harbor', 'Yoğun liman'],
    'journeyLevel2': ['Future Move', 'Gelecek hamle'],
    'journeyLevel3': ['Consequence', 'Alanlar arası aktarım'],
    'journeyLevel4': ['Linked Cargo', 'Bağlı yük'],
    'journeyLevel5': ['Cargo Balance', 'Yük dengesi'],
    'journeyLevel6': ['Cargo Transformation', 'Yük dönüşümü'],
    'journeyLevel7': ['All five mechanics', 'Beş mekanik birlikte'],
    'journeyLocked': ['Locked', 'Kilitli'],
    'journeyOpen': ['Available', 'Açık'],
    'journeyCompleted': ['Completed', 'Tamamlandı'],
    'journeyNext': ['Next level', 'Sonraki bölüm'],
    'journeyLevels': ['Level selection', 'Bölüm seçimi'],
    'journeySaving': ['Saving result…', 'Sonuç kaydediliyor…'],
    'journeySaved': ['Progress saved', 'İlerleme kaydedildi'],
    'journeySaveFailed': [
      'Result not saved. Retry before leaving.',
      'Sonuç kaydedilmedi. Çıkmadan yeniden deneyin.',
    ],
    'journeyRetry': ['Retry saving', 'Kaydetmeyi yeniden dene'],
    'journeyFinished': [
      'Development campaign completed',
      'Geliştirme kampanyası tamamlandı',
    ],
    'journeyExit': [
      'Leave this attempt? Unfinished or unsaved progress will be lost.',
      'Bu denemeden çıkılsın mı? Yarım veya kaydedilmemiş sonuç kaybolur.',
    ],
    'journeyDataError': [
      'Progress cannot be read. Existing data has been preserved.',
      'İlerleme okunamadı. Mevcut veri korundu.',
    ],
    'journeyTime': ['Time', 'Süre'],
    'journeyTimeExpired': ['Time limit reached', 'Süre doldu'],
    'journeyBest': ['Best moves', 'En iyi hamle'],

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
