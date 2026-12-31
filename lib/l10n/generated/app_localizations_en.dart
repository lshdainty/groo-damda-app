// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => '그루 담다';

  @override
  String get actionSave => 'Save';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionConfirm => 'Confirm';

  @override
  String get actionClose => 'Close';

  @override
  String get actionRetry => 'Retry';

  @override
  String get queryRefreshFailed => 'Couldn\'t refresh.';

  @override
  String get queryReferenceFailed => 'Some information couldn\'t be loaded.';

  @override
  String get saveUnconfirmed =>
      'We couldn\'t confirm it was saved. Please check the list.';

  @override
  String get payUnconfirmed =>
      'We couldn\'t confirm the payment. Please check the billing history.';

  @override
  String get stocksStaleLastPrice =>
      'The values shown are the last prices received.';

  @override
  String get stocksStaleLastBalance =>
      'The values shown are the last balance, not live prices.';

  @override
  String get securitiesLeaveBody => 'What you wrote will be discarded.';

  @override
  String get withdrawUnconfirmed =>
      'We couldn\'t confirm the cancellation. Please reopen the app to check.';

  @override
  String get saveRetryLater => 'Please try again in a moment.';

  @override
  String get unconfirmedSave => 'We couldn\'t confirm it was saved.';

  @override
  String get unconfirmedDelete => 'We couldn\'t confirm it was deleted.';

  @override
  String get unconfirmedDisconnect =>
      'We couldn\'t confirm it was disconnected.';

  @override
  String get unconfirmedProcess => 'We couldn\'t confirm it went through.';

  @override
  String get unconfirmedToggle => 'We couldn\'t confirm it changed.';

  @override
  String get unconfirmedConnect => 'We couldn\'t confirm the connection.';

  @override
  String get actionApply => 'Apply';

  @override
  String get actionReset => 'Reset';

  @override
  String get actionSearch => 'Search';

  @override
  String get actionLoading => 'Loading...';

  @override
  String get actionDone => 'Done';

  @override
  String get actionBack => 'Back';

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get actionNext => 'Next';

  @override
  String get pickTime => 'Select time';

  @override
  String get unlockTitle => 'Verify to view amounts';

  @override
  String get unlockBody => 'Enter your password to view amounts again.';

  @override
  String get unlockBiometricReason => 'Verify it\'s you to view amounts again.';

  @override
  String get unlockPasswordLabel => 'Password';

  @override
  String get unlockMismatch => 'Password doesn\'t match.';

  @override
  String get appLockTitle => 'App lock';

  @override
  String get appLockLockedDesc => 'Verify it\'s you to unlock.';

  @override
  String get appLockUnlockAction => 'Unlock';

  @override
  String get appLockPromptReason => 'Verify it\'s you to open the app.';

  @override
  String get appLockUnavailable =>
      'Biometric authentication isn\'t available on this device. Set up a screen lock on your device to use it.';

  @override
  String get screenCaptureBlockTitle => 'Block screen capture';

  @override
  String get screenCaptureBlockDesc =>
      'When on, the screen is hidden from screenshots, screen recordings, and the recent apps preview.';

  @override
  String get screenCaptureBlockDescIos =>
      'When on, the screen is hidden in the app switcher preview. iOS doesn\'t let apps block screenshots or screen recordings.';

  @override
  String nameTooLong(int max) {
    return 'Keep the name to $max characters or fewer.';
  }

  @override
  String get languageKorean => '한국어';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSystem => 'System';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get navTodo => 'To-dos';

  @override
  String get navCalendar => 'Calendar';

  @override
  String get navMemo => 'Memos';

  @override
  String get navExpense => 'Ledger';

  @override
  String get navAsset => 'Assets';

  @override
  String get navDutchPay => 'Dutch pay';

  @override
  String get navSettings => 'Settings';

  @override
  String get navMore => 'More';

  @override
  String get navHome => 'Home';

  @override
  String get navStats => 'Stats';

  @override
  String get navNotifications => 'Notifications';

  @override
  String get navBudget => 'Budget';

  @override
  String get navRecurring => 'Recurring';

  @override
  String get navCategories => 'Categories';

  @override
  String get navPresets => 'Presets';

  @override
  String get navSavingGoals => 'Saving goals';

  @override
  String get navLogout => 'Log out';

  @override
  String get navChangePassword => 'Change password';

  @override
  String get notiTitle => 'Notifications';

  @override
  String get notiEmpty => 'No notifications yet';

  @override
  String get notiMarkAllRead => 'Read all';

  @override
  String notiUnreadHead(String count) {
    return '$count unread';
  }

  @override
  String get notiLoadFailed => 'Couldn\'t load notifications';

  @override
  String get notiLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get notiDeleteFailed => 'Couldn\'t delete the notification.';

  @override
  String get notiUnreadMark => 'Unread';

  @override
  String get notiMarkReadFailed => 'Couldn\'t mark the notification as read.';

  @override
  String get notiMarkAllFailed => 'Couldn\'t mark all notifications as read.';

  @override
  String get notiPrefsSaveFailed =>
      'Couldn\'t save the notification settings. Please try again in a moment.';

  @override
  String get notiSettingsLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get notiThresholdLabel => 'Usage shown as a warning';

  @override
  String get notiThresholdDesc =>
      'Above this value it shows as a warning and you get an alert. Above 100%, an over-budget alert is sent separately.';

  @override
  String notiMore(String title) {
    return 'More for $title';
  }

  @override
  String get notiDeleteTitle => 'Delete notification';

  @override
  String get notiDeleteDescription => 'This can\'t be undone.';

  @override
  String get notiTypeEventReminder => 'Event reminder';

  @override
  String get notiTypeBudgetAlert => 'Budget alert';

  @override
  String get assetTypeBankAccount => 'Checking';

  @override
  String get assetTypeSavings => 'Savings';

  @override
  String get assetTypeCash => 'Cash';

  @override
  String get assetTypeCreditCard => 'Credit card';

  @override
  String get assetTypeCheckCard => 'Check card';

  @override
  String get assetTypeInvestment => 'Investment';

  @override
  String get assetTypeLoan => 'Loan';

  @override
  String get assetGroupAccount => 'Accounts';

  @override
  String get assetGroupCard => 'Cards';

  @override
  String get assetGroupInvestment => 'Investments';

  @override
  String get assetGroupDebt => 'Loans';

  @override
  String get assetCatAccount => 'Account';

  @override
  String get assetSubtypeInstallmentSavings => 'Installment savings';

  @override
  String get assetSubtypeDeposit => 'Deposit';

  @override
  String get assetSubtypeOverdraft => 'Overdraft account';

  @override
  String get assetEmptyState => 'No assets yet';

  @override
  String get assetEmptyHint =>
      'You can add one from Settings → Accounts & cards.';

  @override
  String get assetSummaryColAccounts => 'Accounts';

  @override
  String get assetSummaryColCards => 'Card debt';

  @override
  String get assetTotalNetWorth => 'Total net worth';

  @override
  String get assetVsLastMonth => 'vs. last month';

  @override
  String get deltaBasisLastMonth => 'last month';

  @override
  String get assetGroupEmpty => 'No items registered.';

  @override
  String assetPaymentDayInfo(int day) {
    return 'Pays on day $day';
  }

  @override
  String get assetExcludedFromTotal => 'Excluded from total';

  @override
  String get assetAmountHiddenBadge => 'Amount hidden';

  @override
  String get assetHideThisAmount => 'Hide amount';

  @override
  String get assetHideThisAmountDesc =>
      'Masks only this asset\'s balance. Totals stay visible.';

  @override
  String get assetManageTitle => 'Accounts & cards';

  @override
  String get assetManageAdd => 'Add';

  @override
  String get assetManageEmptyHint =>
      'Tap [Add] to register your first account or card.';

  @override
  String get assetManageLoadFailed => 'Couldn\'t load accounts and cards';

  @override
  String assetHoldingsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count holdings',
      one: '1 holding',
    );
    return '$_temp0';
  }

  @override
  String get assetIncludeInTotal => 'Include in total assets';

  @override
  String get assetIncludeInTotalDesc =>
      'Counts toward net worth and total assets.';

  @override
  String get assetTrendLoadError => 'Couldn\'t load the trend';

  @override
  String get assetTrendEmpty => 'No trend data.';

  @override
  String get assetNetWorth => 'Net worth';

  @override
  String assetCardLimitName(String name) {
    return '$name limit';
  }

  @override
  String assetChartNetWorthName(String amount) {
    return 'Net worth over the last 12 months — this month $amount';
  }

  @override
  String get assetChartTableMonth => 'Month';

  @override
  String get assetChartTableWeek => 'Week';

  @override
  String get assetTxLoadFailed => 'Couldn\'t load the transactions';

  @override
  String get assetTradesLoadFailed => 'Couldn\'t load the trade history info';

  @override
  String get assetMonthTx => 'This month';

  @override
  String get assetHoldingLinkedPending => 'awaiting live price';

  @override
  String get assetPeriodAria => 'Trend period';

  @override
  String get assetLoadFailedSummary => 'Couldn\'t load net worth';

  @override
  String get assetLoadFailedTrend => 'Couldn\'t load the net worth trend';

  @override
  String get assetLoadFailedAssets => 'Couldn\'t load your assets';

  @override
  String get assetLoadFailedGoals => 'Couldn\'t load saving goals';

  @override
  String get assetEmptyCta => 'Go to Accounts & cards';

  @override
  String get assetAccountDelete => 'Delete account';

  @override
  String assetAccountDeleteConfirm(String name) {
    return '\"$name\" will be removed from the list. Linked transactions are kept. This can\'t be undone.';
  }

  @override
  String get assetInstitutionBrand => 'Institution';

  @override
  String get assetBankSearchHint => 'Search institution name';

  @override
  String get assetNickname => 'Nickname';

  @override
  String get assetNicknamePlaceholder => 'e.g. Living expenses account';

  @override
  String get assetNicknameRequired => 'Enter a nickname.';

  @override
  String get assetNicknameDuplicate =>
      'An asset with this alias already exists.';

  @override
  String get assetBalanceLabel => 'Balance';

  @override
  String get assetBalanceEditHint =>
      'Changing the balance treats everything before now as already included. Only later transactions are added.';

  @override
  String get assetOverdraftUsedLabel => 'Amount used';

  @override
  String get assetLoanRemainingLabel => 'Remaining loan amount';

  @override
  String get assetOverdraftLimitLabel => 'Credit line';

  @override
  String get assetOverdraftHint =>
      'Enter the amount used as a positive number. It counts as debt.';

  @override
  String get assetLoanHint => 'Enter the amount you still owe.';

  @override
  String get assetCurrency => 'Currency';

  @override
  String get assetExchangeRate => 'Exchange rate';

  @override
  String assetExchangeRateHint(String code) {
    return 'KRW per 1 $code';
  }

  @override
  String get assetExchangeRateDesc =>
      'Converts the foreign balance or cash to KRW.';

  @override
  String get assetExchangeRateRequired => 'Enter the exchange rate.';

  @override
  String get assetMemoPlaceholder => 'e.g. Last digits 1234';

  @override
  String get assetCreditLimitLabel => 'Credit limit';

  @override
  String get assetPaymentDayLabel => 'Payment day';

  @override
  String get assetPaymentDaySelect => 'Select payment day';

  @override
  String get assetPaymentDay => 'Payment day';

  @override
  String get assetLinkedAccountLabel => 'Linked account';

  @override
  String get assetLinkedAccountSelect => 'Select linked account';

  @override
  String get assetLinkedAccountHint =>
      'Spending on this card is deducted from this account right away.';

  @override
  String get assetPaymentAccountLabel => 'Payment account';

  @override
  String get assetNoBankAccounts => 'No checking account';

  @override
  String get assetPaymentAccountSelect => 'Select payment account';

  @override
  String get assetPaymentAccountHint =>
      'The bill is withdrawn from this account on the payment day.';

  @override
  String get assetCardDelete => 'Delete card';

  @override
  String assetCardDeleteConfirm(String name) {
    return '\"$name\" will be removed from the list. Linked transactions are kept. This can\'t be undone.';
  }

  @override
  String get assetCardProduct => 'Card product';

  @override
  String get assetIncludeDiscontinued => 'Show discontinued cards';

  @override
  String get assetCardSearchHint => 'Search card name';

  @override
  String get assetCardNicknamePlaceholder => 'e.g. Everyday card';

  @override
  String get assetCurrentUsage => 'Unpaid balance';

  @override
  String get assetCurrentUsageHint => 'Enter the amount not yet paid.';

  @override
  String assetOutstandingNow(String amount) {
    return 'Unpaid balance now $amount';
  }

  @override
  String get assetCarryoverLocked => 'Already paid, so it can\'t be changed.';

  @override
  String assetDueCarryoverLabel(String date) {
    return 'Due on $date';
  }

  @override
  String get assetDueCarryoverHint =>
      'The amount your card app shows as due. It leaves your payment account that day.';

  @override
  String get assetCarryoverAfterLabel => 'Spent since then';

  @override
  String assetCarryoverAfterHint(String date) {
    return 'Spent after the last statement. Paid on $date.';
  }

  @override
  String get assetCarryoverAfterHintNoDate => 'Spent after the last statement.';

  @override
  String assetPaymentDayChangeConfirm(
    int month,
    String date,
    String monthName,
  ) {
    return 'The new payment day applies from the next cycle. $monthName charges are still paid on $date.';
  }

  @override
  String get assetNewCard => 'New card';

  @override
  String get assetAnnualFee => 'Annual fee';

  @override
  String get assetCardShortCredit => 'Credit';

  @override
  String get assetCardShortCheck => 'Check';

  @override
  String get assetDiscontinued => 'Discontinued';

  @override
  String get assetInvestDelete => 'Delete investment';

  @override
  String assetInvestDeleteConfirm(String name) {
    return '\"$name\" will be removed from the list. Linked transactions are kept. This can\'t be undone.';
  }

  @override
  String assetDeleteRecurringStop(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The $count recurring transactions using this asset ($names) will also be paused.',
      one:
          'The recurring transaction using this asset ($names) will also be paused.',
    );
    return '$_temp0';
  }

  @override
  String assetDeleteRecurringMore(String names, int count) {
    return '$names and $count more';
  }

  @override
  String get assetDeleteRecurringUnknown =>
      'Any recurring transactions using this asset will also be paused.';

  @override
  String get assetDeleteConfirmStop => 'Delete and pause';

  @override
  String get assetBrokerExchange => 'Brokerage / exchange';

  @override
  String get assetInvestSearchHint => 'Search brokerage name';

  @override
  String get assetProductPlaceholder => 'e.g. Pension savings, Gold holdings';

  @override
  String get assetCategoryCommercialBank => 'Commercial bank';

  @override
  String get assetCategoryInternetBank => 'Internet bank';

  @override
  String get assetCategoryLocalBank => 'Local bank';

  @override
  String get assetCategorySpecialBank => 'Special bank';

  @override
  String get assetCategorySavingsInstitution => 'Savings institution';

  @override
  String get assetCategoryForeignBank => 'Foreign bank';

  @override
  String get assetCategoryOther => 'Other';

  @override
  String get assetCategoryBrokerage => 'Brokerage';

  @override
  String get assetCategoryCommodityExchange => 'Commodity exchange';

  @override
  String get assetCategoryCryptoExchange => 'Crypto exchange';

  @override
  String get assetCardDetail => 'Card details';

  @override
  String get assetInvestDetail => 'Investment details';

  @override
  String get assetAccountDetail => 'Account details';

  @override
  String get assetPeriod3m => '3 months';

  @override
  String get assetPeriod6m => '6 months';

  @override
  String get assetPeriod1y => '1 year';

  @override
  String assetWeeksCount(int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String get assetTrendKindUsage => 'usage trend';

  @override
  String get assetTrendKindValuation => 'valuation trend';

  @override
  String get assetTrendKindBalance => 'balance trend';

  @override
  String assetTrendRecent(String weeks, String kind) {
    return 'Last $weeks $kind';
  }

  @override
  String get assetValueLabelCard => 'Due this month';

  @override
  String get assetValueLabelCheckCard => 'Spent this month';

  @override
  String get assetCheckCardMonthLabel => 'Used this month';

  @override
  String assetMonthTxCount(int count) {
    return 'This month · $count';
  }

  @override
  String get assetValuationShort => 'Valuation';

  @override
  String get assetSeriesUsage => 'Usage';

  @override
  String assetRecentTxCount(int count) {
    return 'Recent transactions · $count';
  }

  @override
  String get assetViewAll => 'View all';

  @override
  String get assetHoldings => 'Holdings';

  @override
  String get tradeTitle => 'Buy / Sell';

  @override
  String get tradeBuy => 'Buy';

  @override
  String get tradeSell => 'Sell';

  @override
  String get tradeRecordBuy => 'Record buy';

  @override
  String get tradeRecordSell => 'Record sell';

  @override
  String get tradeHolding => 'Holding';

  @override
  String get tradeQuantity => 'Quantity';

  @override
  String get tradeAmount => 'Trade amount (KRW)';

  @override
  String get tradeAmountHelp => 'Excluding fees. Enter fees separately below.';

  @override
  String get tradeFee => 'Fees & tax (KRW)';

  @override
  String get tradeMemo => 'Memo';

  @override
  String get tradeMemoPlaceholder => 'Optional';

  @override
  String get tradeSettlement => 'Settlement account';

  @override
  String get tradeSettlementCash => 'Brokerage cash';

  @override
  String get tradeSettlementCashHelp =>
      'Paid from the brokerage cash balance. It may go negative.';

  @override
  String get tradeSettlementAccountHelp =>
      'A transfer covers any shortfall from this account.';

  @override
  String get tradeSettlementDelta => 'Settlement account change';

  @override
  String get tradeCashAfter => 'Cash after trade';

  @override
  String get tradeRealizedPreview => 'Realized P/L';

  @override
  String tradeFundingNotice(String amount) {
    return '$amount moves from the settlement account to cover the shortfall';
  }

  @override
  String get tradeInsufficientCash =>
      'Cash will go negative. It is recorded as is.';

  @override
  String get tradeInsufficientQty => 'Cannot sell more than you hold.';

  @override
  String get tradeQtyRequired => 'Enter the quantity.';

  @override
  String get tradeAmountRequired => 'Enter the trade amount.';

  @override
  String get tradePreview => 'Preview after the trade';

  @override
  String get tradeHistory => 'Trade log';

  @override
  String get tradeDeleted => 'Trade cancelled.';

  @override
  String get tradeDeleteTitle => 'Cancel trade';

  @override
  String get assetDetailTitle => 'Asset details';

  @override
  String get assetNotFoundTitle => 'Asset not found';

  @override
  String get assetDetailDeleteFailed => 'Couldn\'t delete the asset.';

  @override
  String get assetDeleteFailedNoRetry =>
      'Couldn\'t delete the asset. Please try again in a moment.';

  @override
  String get assetNotFoundDesc => 'It was deleted or doesn\'t exist.';

  @override
  String get assetNotFoundAction => 'Go to Assets';

  @override
  String get assetLoadFailTitle => 'Couldn\'t load the asset';

  @override
  String assetMoreOf(String name) {
    return 'More for $name';
  }

  @override
  String get tradeDetailTitle => 'Trade record';

  @override
  String get tradeKind => 'Type';

  @override
  String get tradeHoldingLabel => 'Holding';

  @override
  String get tradeUnitPrice => 'Unit price';

  @override
  String get tradeAmountLabel => 'Trade amount';

  @override
  String get tradeFeeLabel => 'Fees & tax';

  @override
  String get tradeDateTime => 'Trade date';

  @override
  String get tradeTime => 'Trade time';

  @override
  String get tradeDateFieldName => 'Date';

  @override
  String get tradeTimeFieldName => 'Time';

  @override
  String tradeFloorError(String when) {
    return 'Pick a time on or after $when, when this asset was created.';
  }

  @override
  String get tradeFloorErrorNoTime =>
      'You can\'t record a trade before this asset was created. Check the trade date.';

  @override
  String get tradeFutureError =>
      'You can\'t record a trade in the future. Check your device\'s date and time.';

  @override
  String tradeDeleteConfirmTarget(
    String date,
    String name,
    String qty,
    String kind,
  ) {
    return 'Cancel the $kind of $qty $name on $date? Cash and quantity return to their pre-trade state.';
  }

  @override
  String get tradeCancelFailed => 'Couldn\'t cancel the trade.';

  @override
  String holdingAvgPriceInline(String avg) {
    return 'Avg. $avg';
  }

  @override
  String get holdingTotalCost => 'Cost basis';

  @override
  String get holdingTodayChange => 'Today';

  @override
  String tradeHeldSummary(String qty, String qtyUnit, String avg) {
    return 'Holding $qtyUnit · Avg. $avg';
  }

  @override
  String get assetCashBalance => 'Cash';

  @override
  String get assetHoldingKrwInputHint => 'Enter in KRW';

  @override
  String fxApproxKrw(String amount) {
    return '≈ $amount';
  }

  @override
  String get assetHoldingBalance => 'Holdings';

  @override
  String assetHoldingsSummaryUnknown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count holdings · —',
      one: '1 holding · —',
    );
    return '$_temp0';
  }

  @override
  String assetHoldingsSummary(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count holdings · $amount',
      one: '1 holding · $amount',
    );
    return '$_temp0';
  }

  @override
  String assetHoldingRep(String name, int count) {
    return '$name +$count more';
  }

  @override
  String get assetNoHoldings => 'No holdings';

  @override
  String get assetHoldingLinkedBadge => 'Linked';

  @override
  String assetHoldingLinkedSub(String price) {
    return 'Current price $price × quantity';
  }

  @override
  String assetHoldingLinkedDetail(String qty, String price, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$qty shares · Current price $price (linked)',
      one: '$qty share · Current price $price (linked)',
    );
    return '$_temp0';
  }

  @override
  String get assetHoldingManualDetail => 'Manual entry';

  @override
  String get assetHoldingsEmptyEdit =>
      'Add holdings via search. Linked items are valued automatically at current price × quantity.';

  @override
  String get assetHoldingsEmptyManual =>
      'Add your holdings with the button above. No live price — enter the value yourself.';

  @override
  String get assetHoldingsEmptyDetail => 'No holdings yet';

  @override
  String get assetHoldingSearchHint => 'Search stock name';

  @override
  String assetHoldingAddManual(String name) {
    return 'Add \'$name\' manually — enter value';
  }

  @override
  String get assetSharesUnit => 'shares';

  @override
  String get assetHoldingTypeStock => 'Stocks';

  @override
  String get assetHoldingTypeGold => 'Gold';

  @override
  String get assetHoldingTypeCrypto => 'Crypto';

  @override
  String get assetHoldingAddGold => 'Add gold';

  @override
  String get assetGoldProductLinkedDetail => 'Valued at live price × grams';

  @override
  String get assetGoldProductManualDetail =>
      'No live gold price — enter the value yourself';

  @override
  String get assetGoldManualTitle => 'Enter manually';

  @override
  String get assetGoldManualDetail => 'Enter a name and value yourself';

  @override
  String get assetGoldProductsFailed => 'Couldn\'t load gold products';

  @override
  String get assetHoldingsEmptyGold =>
      'Add gold with the button above. Pick a gold product and its value is calculated at live price × grams.';

  @override
  String assetHoldingLinkedDetailQty(String qty, String price) {
    return '$qty · Current price $price (linked)';
  }

  @override
  String assetHoldingLinkedDetailGold(String qty, String price) {
    return '$qty · Current price $price/g (linked)';
  }

  @override
  String get assetHoldingAddCrypto => 'Add crypto';

  @override
  String get assetFxCashUsd => 'USD cash';

  @override
  String get assetFxCashAddUsd => 'Add USD cash';

  @override
  String assetFxCashAmount(String unit) {
    return 'Amount ($unit)';
  }

  @override
  String assetFxCashRateInline(String rate) {
    return 'Rate $rate';
  }

  @override
  String get assetSaveFxNotAllowed =>
      'USD cash can only be kept in a KRW investment account. Keep the currency as KRW or remove the USD cash.';

  @override
  String get assetSaveFxRateInvalid =>
      'Enter a USD cash exchange rate greater than 0.';

  @override
  String get tradeReceiveTo => 'Receive to';

  @override
  String get tradeSettlementFxHelp =>
      'Paid from USD cash. KRW cash stays the same. If it runs short, USD cash goes negative.';

  @override
  String get tradeReceiveCashHelp => 'Sale proceeds go to brokerage cash.';

  @override
  String get tradeReceiveFxHelp =>
      'Sale proceeds go to USD cash. KRW cash stays the same.';

  @override
  String tradeFxAmount(String unit) {
    return 'Trade amount ($unit)';
  }

  @override
  String tradeFxFee(String unit) {
    return 'Fees & tax ($unit)';
  }

  @override
  String get tradeFxRate => 'Exchange rate';

  @override
  String tradeFxRateHelpFromLine(String code) {
    return 'KRW per 1 $code. Starts from the USD cash rate.';
  }

  @override
  String tradeFxRateHelpNoLine(String code) {
    return 'KRW per 1 $code. Enter the rate applied to this trade.';
  }

  @override
  String tradeFxAfter(String name) {
    return '$name after trade';
  }

  @override
  String tradeFxBefore(String amount) {
    return 'Before $amount';
  }

  @override
  String get tradeFxKrw => 'In KRW';

  @override
  String tradeFxFeeKrw(String amount) {
    return 'Fee $amount';
  }

  @override
  String tradeFxLineCreated(String name) {
    return 'Saving creates a new $name line.';
  }

  @override
  String tradeFxNegative(String name) {
    return '$name will go negative. It is recorded as is.';
  }

  @override
  String get tradeFxAmountLabel => 'Foreign trade amount';

  @override
  String get tradeFxFeeLabel => 'Foreign fees';

  @override
  String get tradeSettledWith => 'Paid with';

  @override
  String get tradeSaveFxRate => 'Enter an exchange rate greater than 0.';

  @override
  String get assetHoldingUnitGram => 'g';

  @override
  String get assetHoldingUnitCount => 'units';

  @override
  String get assetHoldingNamePlaceholder => 'Item name';

  @override
  String assetHoldingQtyUnit(String qty, String unit) {
    return '$qty $unit';
  }

  @override
  String assetTodayChange(String amount) {
    return 'Today $amount';
  }

  @override
  String assetSharesCount(String n, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$n shares',
      one: '$n share',
    );
    return '$_temp0';
  }

  @override
  String assetUnitsCount(String n, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$n units',
      one: '$n unit',
    );
    return '$_temp0';
  }

  @override
  String get assetUnlink => 'Unlink';

  @override
  String get stockSecurityTypeIndex => 'Index';

  @override
  String get stockSecurityTypeWarrant => 'Warrant';

  @override
  String get stockMarketKospi => 'KOSPI';

  @override
  String get stockMarketKosdaq => 'KOSDAQ';

  @override
  String get stockMarketKonex => 'KONEX';

  @override
  String get stockMarketKrxIdx => 'KRX index';

  @override
  String get stockMarketUs => 'US';

  @override
  String get stockMarketNasdaq => 'NASDAQ';

  @override
  String get stockMarketNyse => 'NYSE';

  @override
  String get stockMarketNyseAmerican => 'NYSE American';

  @override
  String get stockMarketCboe => 'Cboe';

  @override
  String get stockMarketOtc => 'OTC';

  @override
  String get stockMarketTxse => 'TXSE';

  @override
  String get stockMarketShs => 'Shanghai';

  @override
  String get stockMarketShi => 'SSE index';

  @override
  String get stockMarketSzs => 'Shenzhen';

  @override
  String get stockMarketSzi => 'SZSE index';

  @override
  String get stockMarketTse => 'Tokyo';

  @override
  String get stockMarketHks => 'Hong Kong';

  @override
  String get stockMarketHnx => 'Hanoi';

  @override
  String get stockMarketHsx => 'Ho Chi Minh';

  @override
  String get assetChartNoData => 'No data to show';

  @override
  String get assetNoLinkedTx => 'No linked transactions.';

  @override
  String assetPayConfirmMessage(String amount) {
    return 'Pay the $amount due now?';
  }

  @override
  String assetPayConfirmDateSuffix(String date) {
    return ' This is the amount due $date.';
  }

  @override
  String get assetCancelPayment => 'Cancel payment';

  @override
  String assetCancelPaymentConfirm(String amount, String date) {
    return 'Reverts the $amount paid on $date. The account balance and card billing return to the state before payment.';
  }

  @override
  String get assetInstallmentPayoff => 'Pay off remaining';

  @override
  String assetInstallmentPayoffConfirm(String amount) {
    return 'Add the remaining $amount to this billing cycle? No further installments will be charged.';
  }

  @override
  String get assetInstallmentPayoffUndo => 'Undo';

  @override
  String get assetInstallmentPayoffUndoConfirm =>
      'Cancel the payoff and return to the original installment schedule?';

  @override
  String get assetInstallmentPaidOffBadge => 'Paid off';

  @override
  String assetInstallmentBadge(int months) {
    return '$months-mo installment';
  }

  @override
  String assetInstallmentSeq(int seq, int total) {
    return 'Payment $seq of $total';
  }

  @override
  String assetInstallmentPrincipal(String amount) {
    return 'Principal $amount';
  }

  @override
  String get assetInstallmentFallback => 'Installment';

  @override
  String get assetLumpSumLabel => 'One-time';

  @override
  String get assetAlreadyPaidLabel => 'Prepaid';

  @override
  String get assetPayNow => 'Pay now';

  @override
  String get assetPayFailed =>
      'Couldn\'t process the payment. Please try again in a moment.';

  @override
  String get assetInstallmentPayoffFailed =>
      'Couldn\'t pay off the installment.';

  @override
  String get assetInstallmentPayoffUndoFailed =>
      'Couldn\'t undo the installment payoff.';

  @override
  String get assetCancelPaymentFailed => 'Couldn\'t cancel the payment.';

  @override
  String get assetPayAction => 'Pay';

  @override
  String get assetPayAmount => 'Payment amount';

  @override
  String assetPayRemainder(String amount) {
    return 'The remaining $amount will be paid on the payment day.';
  }

  @override
  String assetPayMoveNote(String amount) {
    return 'Only $amount counted as card usage will leave the account. The rest is recorded as billed only.';
  }

  @override
  String get assetPayNoAccountNote =>
      'No payment account is linked, so the usage is settled without a transfer.';

  @override
  String get assetBillingLoadError => 'Couldn\'t load billing info';

  @override
  String get assetScheduledTag => 'Upcoming';

  @override
  String get assetPaidDone => 'Paid';

  @override
  String get assetLimitUsage => 'Limit usage';

  @override
  String assetLimitPctUsed(String pct) {
    return '$pct used';
  }

  @override
  String assetLimitOf(String used, String limit) {
    return '$used / Limit $limit';
  }

  @override
  String assetLimitRemain(String amount) {
    return 'Remaining $amount';
  }

  @override
  String assetPerfRemain(String amount) {
    return '$amount to target';
  }

  @override
  String get assetUsageHistory => 'Usage history';

  @override
  String get assetSortRecent => 'Recent';

  @override
  String get assetSortAmount => 'Amount';

  @override
  String get assetSortCategory => 'Category';

  @override
  String assetDueOn(String date) {
    return 'Paid $date';
  }

  @override
  String get assetDueThisMonth => 'Due this month';

  @override
  String get assetUsagePeriodLabel => 'Card usage period';

  @override
  String get assetCycleMix => 'This cycle';

  @override
  String assetPerfTitle(String month, String monthName) {
    return '$monthName target';
  }

  @override
  String get assetPerfAchieved => 'Target met';

  @override
  String get assetPayAmountEmpty => 'Enter the payment amount.';

  @override
  String assetPayAmountOver(String amount) {
    return 'The payment can be up to $amount.';
  }

  @override
  String assetYearLabel(String year) {
    return '$year';
  }

  @override
  String get assetSortAria => 'Sort usage history';

  @override
  String get assetPeriodPick => 'Billing cycle';

  @override
  String get assetNoUsage => 'No usage history yet.';

  @override
  String assetMonthlyPaymentDay(int day) {
    return 'Day $day each month';
  }

  @override
  String get todoTitle => 'To-dos';

  @override
  String get todoStatusCompleted => 'Completed';

  @override
  String get todoStatusInProgress => 'In progress';

  @override
  String get todoTypeTask => 'To-do';

  @override
  String get todoPriorityMedium => 'Medium';

  @override
  String get memoTitle => 'Memos';

  @override
  String get memoEmpty => 'No memos';

  @override
  String get memoSearchEmpty => 'No matching memos';

  @override
  String get memoSearchHint => 'Search memos';

  @override
  String get memoPin => 'Pin';

  @override
  String get memoUnpin => 'Unpin';

  @override
  String get calEventAdd => 'Add event';

  @override
  String get calEventEdit => 'Edit event';

  @override
  String get calEventDelete => 'Delete event';

  @override
  String get calMyCalendars => 'My calendars';

  @override
  String get calAllDay => 'All day';

  @override
  String get calRepeat => 'Repeat';

  @override
  String get calRepeatDaily => 'Daily';

  @override
  String get calRepeatWeekly => 'Weekly';

  @override
  String get calRepeatMonthly => 'Monthly';

  @override
  String get calRepeatYearly => 'Yearly';

  @override
  String get calLocation => 'Location';

  @override
  String get calStartDate => 'Start';

  @override
  String get calEndDate => 'End';

  @override
  String get calFieldTitle => 'Title';

  @override
  String get calFieldDescription => 'Description';

  @override
  String get calFieldCalendar => 'Calendar';

  @override
  String get calFieldLabel => 'Label';

  @override
  String get calFieldColor => 'Color';

  @override
  String get calFieldName => 'Name';

  @override
  String get calFieldReminder => 'Reminders';

  @override
  String get calTitlePlaceholder => 'e.g. Dental checkup';

  @override
  String get calDescriptionPlaceholder => 'e.g. What to bring';

  @override
  String get calLocationPlaceholder => 'e.g. 3rd floor meeting room';

  @override
  String get calNoLabel => 'No label';

  @override
  String get calLabelNamePlaceholder => 'e.g. Important, Deadline, Meeting';

  @override
  String get calCalendarNamePlaceholder => 'e.g. Family, Work, Workout';

  @override
  String get calCalendarNameFieldPlaceholder => 'Calendar name';

  @override
  String get calInviteCodePlaceholder => 'Paste the invite code you received';

  @override
  String get calRecurrenceNone => 'Does not repeat';

  @override
  String get calFormNone => 'None';

  @override
  String get calFormNoReminder => 'No reminder';

  @override
  String get calFormCalendarLoadFailed => 'Couldn\'t load';

  @override
  String get calFormCalendarSharedLocked =>
      'Events in a shared calendar can\'t be moved to another calendar';

  @override
  String get calFormLabelHint =>
      'Create labels in Settings under Calendar labels';

  @override
  String get calFormStartDay => 'Start date';

  @override
  String get calFormStartTime => 'Start time';

  @override
  String get calFormEndDay => 'End date';

  @override
  String get calFormEndTime => 'End time';

  @override
  String get calFormEndBeforeStart => 'End cannot be before the start';

  @override
  String get calFormTitleRequired => 'Enter a title';

  @override
  String get calFormRows => 'Event details';

  @override
  String get calFormRowsMore => 'Repeat, reminder, location and description';

  @override
  String get calLeftSaveFailed => 'Couldn\'t save the event.';

  @override
  String get calFormSaveFailed =>
      'Couldn\'t save the event. Please try again in a moment.';

  @override
  String get calFormDeleteFailed => 'Couldn\'t delete the event.';

  @override
  String calReminderMinutesBefore(int n) {
    return '$n min before';
  }

  @override
  String get calReminderHourBefore => '1 hour before';

  @override
  String get calReminderDayBefore => '1 day before';

  @override
  String calEventDeleteConfirm(String title) {
    return 'Delete the \"$title\" event? This can\'t be undone.';
  }

  @override
  String calEventDeleteConfirmRecurring(String title) {
    return '\"$title\" is a repeating event, so every occurrence will be deleted. This can\'t be undone.';
  }

  @override
  String get calLabelsTitle => 'Calendar labels';

  @override
  String calAllLabelsCount(int count) {
    return 'All labels · $count';
  }

  @override
  String get calLabelsEmpty => 'No labels yet';

  @override
  String get calLabelsEmptyHint => 'Create one with \'Add label\' above';

  @override
  String get calLabelsIntro =>
      'These labels are shared by every calendar. Pick one when you create an event.';

  @override
  String get calNewLabel => 'Add label';

  @override
  String get calEditLabel => 'Edit label';

  @override
  String get calPreview => 'Preview';

  @override
  String get calDeleteLabelTitle => 'Delete label';

  @override
  String calDeleteLabelConfirm(String name) {
    return 'Delete the \"$name\" label? Events with this label stay, without a label. This can\'t be undone.';
  }

  @override
  String get calDatePicker => 'Select month';

  @override
  String calFilterChipName(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count calendars',
      one: '1 calendar',
    );
    return 'Showing $_temp0';
  }

  @override
  String calMoreEvents(int count) {
    return '+$count';
  }

  @override
  String get calCalendarsLoadFailed => 'Couldn\'t load calendars';

  @override
  String get calEventsLoadFailed => 'Couldn\'t load events';

  @override
  String calCalendarChipCount(int count) {
    return '$count';
  }

  @override
  String get calNoCalendars => 'No calendars.';

  @override
  String get calOtherSources => 'Other sources';

  @override
  String get calHolidays => 'Holidays';

  @override
  String get calEventTypePersonal => 'Personal';

  @override
  String get calEventTypeWork => 'Work';

  @override
  String get calEventTypeBirthday => 'Birthday';

  @override
  String get calEventTypeHoliday => 'Holiday';

  @override
  String get calManageShareSettings => 'Calendars';

  @override
  String get calNoEventsThisDay => 'No events on this day.';

  @override
  String calEventTotalCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
      zero: 'No events',
    );
    return '$_temp0';
  }

  @override
  String get calManageShareTitle => 'Calendars';

  @override
  String get calJoinByCode => 'Join with invite code';

  @override
  String get calShareIntro =>
      'Create a calendar and invite members to manage events together with family and friends.';

  @override
  String get calJoinSectionTitle => 'Invite code';

  @override
  String get calRoleOwner => 'Owner';

  @override
  String get calRoleEditor => 'Can edit';

  @override
  String get calRoleViewer => 'View only';

  @override
  String get calNewCalendar => 'Add calendar';

  @override
  String calMyCalendarsCount(int count) {
    return 'My calendars · $count';
  }

  @override
  String get calNoOwnedCalendars => 'You don\'t own any calendars yet';

  @override
  String calSharedCalendarsCount(int count) {
    return 'Shared calendars · $count';
  }

  @override
  String get calNoSharedCalendars => 'No shared calendars';

  @override
  String get calDefault => 'Default';

  @override
  String get calOnlyMe => 'Only me';

  @override
  String calMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get calJoinCardBody =>
      'Enter a shared invite code to join that calendar.';

  @override
  String get calJoin => 'Join';

  @override
  String get calCreate => 'Create';

  @override
  String calJoinedCalendar(String name) {
    return 'Joined the \"$name\" calendar.';
  }

  @override
  String get calInviteCode => 'Invite code';

  @override
  String get calDeleteCalendar => 'Delete calendar';

  @override
  String get calInviteCodeRegenerated => 'New invite code created.';

  @override
  String get calInviteCodeCopied => 'Invite code copied.';

  @override
  String get calRemoveMember => 'Remove member';

  @override
  String calRemoveMemberConfirm(String name) {
    return 'Remove \"$name\" from this calendar?';
  }

  @override
  String get calRemove => 'Remove';

  @override
  String calDeleteCalendarConfirm(String name) {
    return 'Delete the \"$name\" calendar? Events move to the default calendar. This can\'t be undone.';
  }

  @override
  String get calDeleteCalendarFailed => 'Couldn\'t delete the calendar.';

  @override
  String get calTransferAndLeave => 'Hand over and leave';

  @override
  String get calTransferPickTitle => 'Choose the new owner';

  @override
  String get calTransferPickHint =>
      'You can hand over to a member who can edit. If no one can edit, you can choose a view-only member.';

  @override
  String get calTransferReaderLocked => 'Not available while a member can edit';

  @override
  String get calTransferConfirmTitle => 'Hand over ownership?';

  @override
  String calTransferConfirm(String member, String calendar) {
    return '$member becomes the owner of the \"$calendar\" calendar and you leave it. Events you wrote stay in the calendar.';
  }

  @override
  String get calTransferAction => 'Hand over and leave';

  @override
  String get calTransferFailed => 'Couldn\'t hand over ownership.';

  @override
  String get calLeaveCalendar => 'Leave calendar';

  @override
  String calLeaveConfirm(String name) {
    return 'Leave the \"$name\" calendar? You won\'t see its events anymore. Events you wrote stay in the calendar.';
  }

  @override
  String get calLeaveAction => 'Leave';

  @override
  String get calLeaveFailed => 'Couldn\'t leave the calendar.';

  @override
  String get calLabelDeleteFailed => 'Couldn\'t delete the label.';

  @override
  String get calCopy => 'Copy';

  @override
  String get calRegenerate => 'Generate new';

  @override
  String get calMembers => 'Members';

  @override
  String calMembersCount(int count) {
    return 'Members · $count';
  }

  @override
  String get calMemberLoadFailed => 'Couldn\'t load members';

  @override
  String get calManageNameTitle => 'Calendar name';

  @override
  String get calNameRequired => 'Please enter a calendar name.';

  @override
  String get calInviteHint =>
      'Share this code to let others join the calendar.';

  @override
  String get calManageSaveFailed =>
      'Couldn\'t save. Please try again in a moment.';

  @override
  String get calCreateFailed => 'Couldn\'t save. Please try again in a moment.';

  @override
  String get calJoinInvalidCode => 'Please check the invite code.';

  @override
  String get calJoinAlreadyMember => 'You have already joined this calendar.';

  @override
  String get calRemoveMemberFailed => 'Couldn\'t remove the member.';

  @override
  String get calColorChangeFailed =>
      'Couldn\'t change the color. Please try again in a moment.';

  @override
  String get calRoleChangeFailed => 'Couldn\'t change the permission.';

  @override
  String get calRegenerateFailed => 'Couldn\'t create a new invite code.';

  @override
  String get calInviteNone => 'Sharing off';

  @override
  String get calInviteOffHint =>
      'Create an invite code to let others join this calendar.';

  @override
  String get calCreateCode => 'Create';

  @override
  String get calStopSharing => 'Turn off';

  @override
  String get calStopSharingFailed => 'Couldn\'t turn off the invite code.';

  @override
  String get calSharingStopped =>
      'Invite code turned off. Current members stay.';

  @override
  String get calJoinRateLimited =>
      'Too many incorrect invite codes. Please try again in a moment.';

  @override
  String get calJoinCodeRequired => 'Please enter the invite code.';

  @override
  String get calLabelNameRequired => 'Please enter a label name.';

  @override
  String get calLabelNameDuplicate => 'A label with that name already exists.';

  @override
  String get calLabelSaveFailed =>
      'Couldn\'t save. Please try again in a moment.';

  @override
  String get calMeSuffix => '(me)';

  @override
  String calMemberManage(String name) {
    return 'Manage $name';
  }

  @override
  String get calChangeToEditor => 'Make editor';

  @override
  String get calChangeToViewer => 'Make read only';

  @override
  String get calAdd => 'Add';

  @override
  String get calJoinFailed => 'Couldn\'t join. Please try again in a moment.';

  @override
  String get calUpdateFailed =>
      'Couldn\'t change the calendar visibility. Please try again in a moment.';

  @override
  String get importExecuteFailed => 'Couldn\'t import the data.';

  @override
  String get calCalendarLoadError => 'Couldn\'t load calendars';

  @override
  String get calLabelLoadError => 'Couldn\'t load labels';

  @override
  String get dashThisMonthExpense => 'This month\'s expense';

  @override
  String get dashRecent => 'Recent transactions';

  @override
  String get dashUpcoming => 'Upcoming events';

  @override
  String get dashRecentTodos => 'Recent to-dos';

  @override
  String dashOverdue(int count) {
    return 'Overdue $count';
  }

  @override
  String dashOverdueRead(int count) {
    return 'Overdue $count';
  }

  @override
  String get dashTodayLabel => 'Today';

  @override
  String get dashTomorrowLabel => 'Tomorrow';

  @override
  String dashDaysLeft(int n) {
    return '${n}d';
  }

  @override
  String get dashVsLastMonth => 'vs. last month';

  @override
  String get dashLiabilities => 'Liabilities';

  @override
  String dashMonthLedger(int month, String monthName) {
    return '$monthName ledger';
  }

  @override
  String dashDailyAvg(String amount) {
    return 'You spent $amount a day on average.';
  }

  @override
  String dashVsPrevLess(String rate) {
    return 'You spent $rate less than last month.';
  }

  @override
  String dashVsPrevMore(String rate) {
    return 'You spent $rate more than last month.';
  }

  @override
  String get dashVsPrevSame => 'You spent the same as last month.';

  @override
  String get dashNoCategoryData => 'No spending this month';

  @override
  String get dashNoBudget => 'No budgets set';

  @override
  String get dashTodaySpend => 'Spent today';

  @override
  String get dashNoTodaySpend => 'Nothing spent today yet';

  @override
  String get dashViewAll => 'View all';

  @override
  String get dashHideAmountsSettings => 'Hide amounts settings';

  @override
  String get dashNoLastMonth => 'No record for last month';

  @override
  String dashBudgetOf(String name) {
    return '$name budget';
  }

  @override
  String get dashBudgetTotal => 'Total budget';

  @override
  String dashCategoryChartLabel(int month, String total, String monthName) {
    return '$monthName spending by category, total $total';
  }

  @override
  String get dashCategoryOthers => 'Others';

  @override
  String get dashTableShare => 'Share';

  @override
  String get dashTableAmount => 'Amount';

  @override
  String get dashFailNetWorth => 'Couldn\'t load net worth';

  @override
  String get dashFailMonth => 'Couldn\'t load this month\'s ledger';

  @override
  String get dashFailCategory => 'Couldn\'t load categories';

  @override
  String get dashFailBudget => 'Couldn\'t load budgets';

  @override
  String get dashFailUpcoming => 'Couldn\'t load upcoming events';

  @override
  String get dashFailTodos => 'Couldn\'t load recent to-dos';

  @override
  String get dashFailToday => 'Couldn\'t load today\'s spending';

  @override
  String get dashFailDesc => 'Please try again in a moment.';

  @override
  String get expFilterAll => 'All';

  @override
  String get expFilterIncome => 'Income';

  @override
  String get expFilterExpense => 'Expense';

  @override
  String get expAdd => 'Add transaction';

  @override
  String get expEdit => 'Edit transaction';

  @override
  String get expDelete => 'Delete transaction';

  @override
  String get expAmount => 'Amount';

  @override
  String get expCategory => 'Category';

  @override
  String get expDate => 'Date';

  @override
  String get expPaymentMethod => 'Payment method';

  @override
  String get expForeignPayment => 'Foreign payment';

  @override
  String get expCurrency => 'Currency';

  @override
  String get expExchangeRate => 'Exchange rate';

  @override
  String get expInstallment => 'Installment';

  @override
  String get expRefund => 'Refund';

  @override
  String get expRefundConfirmTitle => 'Mark as refunded';

  @override
  String expRefundConfirmBody(String amount, String asset) {
    return 'Marks this transaction as refunded. It leaves your totals, and $amount returns to $asset.';
  }

  @override
  String get expRefundConfirmBodyRecordOnly =>
      'Marks this transaction as refunded. It leaves your totals.';

  @override
  String get expRefundConfirmBodyCardNoAccount =>
      'No payment account is linked, so only the card balance is adjusted.';

  @override
  String get expRefundDate => 'Refund date';

  @override
  String get expRefundConfirm => 'Mark refunded';

  @override
  String expRefundedAt(String date) {
    return 'Refunded · $date — left out of your totals.';
  }

  @override
  String get expRefundCancel => 'Undo refund';

  @override
  String get expRefundCancelConfirm =>
      'Remove the refund mark? This transaction counts in your totals again, and any refunded amount is reversed.';

  @override
  String get expRefundCancelConfirmPlain =>
      'Remove the refund mark? This transaction counts in your totals again.';

  @override
  String get expRefundedBadge => 'Refunded';

  @override
  String expRefundedToast(String amount) {
    return '$amount of what you paid early went back to your account.';
  }

  @override
  String get expLumpSum => 'Lump sum';

  @override
  String expInstallmentMonths(int months) {
    return '$months months';
  }

  @override
  String get expDescription => 'Memo';

  @override
  String get expTypeIncome => 'Income';

  @override
  String get expTypeExpense => 'Expense';

  @override
  String get transferFeePrefix => 'Fee';

  @override
  String transferReceivedTag(String amount) {
    return 'Received $amount';
  }

  @override
  String get transferReceived => 'Amount received';

  @override
  String get transferPrincipal => 'Principal';

  @override
  String get transferWithdrawn => 'Total withdrawn';

  @override
  String get transferDeleteConfirm =>
      'Delete this transfer? Both accounts\' balances go back to before the transfer. This can\'t be undone.';

  @override
  String get transferDeleteTitle => 'Delete transfer';

  @override
  String get transferAutoTradeSettlement =>
      'Created automatically to cover a shortfall when buying. It disappears when the purchase is cancelled.';

  @override
  String get transferAutoCardPayment =>
      'Created by a card auto-payment. It is tied to the billing cycle and cannot be edited separately.';

  @override
  String get transferAutoCardRefund =>
      'Created to return a card overpayment to the payment account. Adjust the card balance directly and it reconciles automatically the next day.';

  @override
  String get transferAutoDefault =>
      'Created automatically. It disappears when the original is deleted.';

  @override
  String updateAvailable(String version) {
    return 'Version $version is available';
  }

  @override
  String get updateSheetChanges => 'What\'s new';

  @override
  String get updateSheetNow => 'Update';

  @override
  String get updateSheetRetry => 'Try again';

  @override
  String get updateSheetDownloading => 'Downloading';

  @override
  String get updateSheetOpening => 'Opening the installer';

  @override
  String get updateSheetFailed =>
      'Couldn\'t download in the app, so we\'re opening your browser.';

  @override
  String get updateApkRejected =>
      'The downloaded file isn\'t an update for this app, so we didn\'t install it.';

  @override
  String get updateTitle => 'Update';

  @override
  String updateGateTitle(String version) {
    return 'Version $version is here';
  }

  @override
  String get updateGateInstall => 'Install';

  @override
  String get updateGateForcedCancelBody =>
      'This update includes changes you must install.';

  @override
  String get updateCheckFailedTitle => 'Couldn\'t check for updates';

  @override
  String get updateUpToDate => 'You\'re up to date';

  @override
  String updateCurrentBuild(String build) {
    return 'Current build $build';
  }

  @override
  String get updateCheckFailed => 'Couldn\'t check for a new version.';

  @override
  String get updateRequiredDesc =>
      'This update is required. You can\'t use the app until you install it.';

  @override
  String get expScheduled => 'Scheduled';

  @override
  String get expTypeTransfer => 'Transfer';

  @override
  String get expFee => 'Fee';

  @override
  String get expFilter => 'Filter';

  @override
  String get expFilterMin => 'Min.';

  @override
  String get expFilterMax => 'Max.';

  @override
  String get expFilterPeriod => 'Period';

  @override
  String get expSplit => 'Split transaction';

  @override
  String get expConvertRecurring => 'To recurring';

  @override
  String get expSummaryIncome => 'Income';

  @override
  String get expSummaryExpense => 'Expense';

  @override
  String get expSummaryBalance => 'Balance';

  @override
  String get budgetCategoryAdd => 'Add category budget';

  @override
  String get budgetCategoryEdit => 'Edit category budget';

  @override
  String get budgetSubmitAdd => 'Add';

  @override
  String get budgetFormAmountLabel => 'Budget';

  @override
  String get budgetFormCategoryPlaceholder => 'Select category';

  @override
  String get budgetFormQuickAmounts => 'Quick amounts';

  @override
  String get budgetFormErrCategory => 'Select a category.';

  @override
  String get budgetFormErrTotal => 'Enter the total budget.';

  @override
  String get budgetFormErrAmount => 'Enter the budget.';

  @override
  String get amountTooLarge => 'Amount can be up to ₩10,000,000,000.';

  @override
  String amountTooLargeAt(String limit) {
    return 'Amount can be up to $limit.';
  }

  @override
  String get amountLimitBalance => '₩100,000,000,000';

  @override
  String get budgetPickUsed => 'Already has a budget this month';

  @override
  String get budgetPickAllBudgeted =>
      'Every expense category already has a budget.';

  @override
  String get budgetPickNoCategory =>
      'There are no expense categories to budget.';

  @override
  String get budgetPickLoadFailTitle => 'Couldn\'t load the categories';

  @override
  String get budgetPickLoadFailDesc => 'Please try again in a moment.';

  @override
  String budgetDeleteTitle(String name) {
    return 'Delete the \"$name\" budget?';
  }

  @override
  String get budgetDeleteConfirm => 'This can\'t be undone.';

  @override
  String get budgetDeleteFailed => 'Couldn\'t delete the budget.';

  @override
  String budgetDeleteTotalTitle(int month, String monthName) {
    return 'Delete the $monthName total budget?';
  }

  @override
  String get budgetDeleteTotalConfirm =>
      'Your category budgets stay as they are. This can\'t be undone.';

  @override
  String get budgetSaveFailed => 'Couldn\'t save the budget.';

  @override
  String get assetSaveFailed => 'Couldn\'t save the asset.';

  @override
  String get assetSaveCardForeign => 'Cards can only be registered in KRW.';

  @override
  String get assetSaveRateRequired =>
      'Enter the exchange rate to save a foreign-currency asset.';

  @override
  String get tradeLeftSaveFailed => 'Couldn\'t save the trade.';

  @override
  String get tradeSaveFailed => 'Couldn\'t process the trade.';

  @override
  String get tradeSaveInsufficientQty => 'Not enough shares held.';

  @override
  String get budgetSelectMonth => 'Select month';

  @override
  String budgetMonthOverallCap(int month, String monthName) {
    return '$monthName total budget';
  }

  @override
  String get budgetOverallCapDesc =>
      'The cap for this month\'s total spending (including spending without a category budget).';

  @override
  String get budgetOverallCapEmptyHint =>
      'There is no total budget yet. You can set this month\'s spending limit in Settings.';

  @override
  String budgetEmptyMonthTitle(int month, String monthName) {
    return 'No budget for $monthName yet';
  }

  @override
  String get budgetEmptyMonthDesc =>
      'Set a budget to see what you spent and what is left at a glance.';

  @override
  String get budgetFailCompliance => 'Couldn\'t load the budget compliance';

  @override
  String get budgetManagerLoadFailed => 'Couldn\'t load budgets';

  @override
  String budgetCategoryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String budgetOverLimit(String amount) {
    return 'Over limit by $amount';
  }

  @override
  String get budgetTableMonth => 'Month';

  @override
  String get budgetCurrentCategorySum => 'Current category limit total';

  @override
  String budgetPercentUsed(String pct) {
    return '$pct used';
  }

  @override
  String budgetRemaining(String amount) {
    return 'Remaining $amount';
  }

  @override
  String budgetOverBy(String amount) {
    return 'Over by $amount';
  }

  @override
  String get budgetOverallCapLabel => 'Total budget';

  @override
  String get budgetCategoryAllocated => 'Category allocated';

  @override
  String get budgetAllocatable => 'Allocatable';

  @override
  String budgetOverAllocatedWarning(String amount) {
    return 'Category limits exceed the total budget by $amount. Raise the total budget or lower the category limits.';
  }

  @override
  String get budgetSpendingPace => 'Spending pace';

  @override
  String get budgetPaceBarName => 'Spending pace this month';

  @override
  String budgetPaceBarValue(String used, String elapsed) {
    return '$used used · $elapsed of the month passed';
  }

  @override
  String get budgetPaceOnTrack => 'On pace';

  @override
  String get budgetPaceFast => 'Too fast';

  @override
  String budgetMonthElapsed(String pct) {
    return '$pct of month elapsed ↑';
  }

  @override
  String get budgetDailyAvg => 'Daily average';

  @override
  String get budgetDailyRecommended => 'Recommended per remaining day';

  @override
  String get budgetStatusTitle => 'Budget status';

  @override
  String get budgetOver => 'Over';

  @override
  String get budgetHealthy => 'On track';

  @override
  String get budgetByCategory => 'Budget by category';

  @override
  String budgetCountSet(int count) {
    return '$count set';
  }

  @override
  String get budgetNoCategoryBudgets => 'No category budgets';

  @override
  String get budgetGoToSettings => 'Go set a budget';

  @override
  String budgetCategoryFallback(int id) {
    return 'Category #$id';
  }

  @override
  String get budgetComplianceTitle => 'Last 6 months compliance';

  @override
  String get budgetComplianceSubtitle => 'Spending vs. limit %';

  @override
  String get budgetNoComplianceData => 'No compliance data yet';

  @override
  String get budgetVsLimit => 'vs. limit';

  @override
  String get budgetLimit => 'Limit';

  @override
  String get budgetSetup => 'Budget settings';

  @override
  String get budgetCopyLastMonth => 'Copy last month\'s budget?';

  @override
  String budgetCopyOverwriteMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count budgets this month will be replaced with last month\'s.',
      one: '1 budget this month will be replaced with last month\'s.',
    );
    return '$_temp0 This can\'t be undone.';
  }

  @override
  String budgetCopyPartialFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count budgets couldn\'t be copied.',
      one: '1 budget couldn\'t be copied.',
    );
    return '$_temp0';
  }

  @override
  String get budgetCopiedDone => 'Last month\'s budget was copied.';

  @override
  String get budgetCopyUndo => 'Undo';

  @override
  String budgetCopyUndoPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count budgets couldn\'t be undone.',
      one: '1 budget couldn\'t be undone.',
    );
    return '$_temp0';
  }

  @override
  String get budgetCopyLastMonthBtn => 'Copy last month';

  @override
  String budgetMonthTotal(int month, String monthName) {
    return '$monthName total budget';
  }

  @override
  String get budgetNotSet => 'Not set';

  @override
  String get budgetUsed => 'Used';

  @override
  String get budgetAllocated => 'Allocated';

  @override
  String budgetByCategoryCount(int count) {
    return 'Budget by category · $count';
  }

  @override
  String get budgetAdd => 'Add budget';

  @override
  String get budgetNoCategorySet => 'No category budgets set';

  @override
  String get cardBenefitTypeDiscount => 'Discount';

  @override
  String get cardBenefitTypePoint => 'Points';

  @override
  String get cardBenefitTypeMileage => 'Mileage';

  @override
  String get cardBenefitsTitle => 'Card benefits';

  @override
  String get cardSearchHintFull => 'Search by card name or issuer';

  @override
  String get cardDetailLoadError => 'Couldn\'t load card information';

  @override
  String get cardLastMonthPerf => 'Last month spend';

  @override
  String get cardKeyBenefitTags => 'Key benefit tags';

  @override
  String cardBenefitDetailCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count benefits',
      one: '1 benefit',
    );
    return '$_temp0';
  }

  @override
  String get cardExpandAll => 'Expand all';

  @override
  String get cardCollapseAll => 'Collapse all';

  @override
  String get cardCautions => 'Notes';

  @override
  String get cardNone => 'None';

  @override
  String get cardFeeUnknown => 'Unknown';

  @override
  String get cardFeeFree => 'Free';

  @override
  String get cardPerfNone => 'No spending requirement';

  @override
  String cardFeeDomesticOnly(String amount) {
    return 'Domestic only $amount';
  }

  @override
  String cardPerfMin(String amount) {
    return '$amount or more';
  }

  @override
  String cardPerfMonthly(String amount) {
    return 'Spending $amount';
  }

  @override
  String get cardIncludeDiscontinued => 'Include discontinued cards';

  @override
  String cardTotalCount(int count, String countText) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countText cards',
      one: '$countText card',
    );
    return '$_temp0';
  }

  @override
  String get cardNoResults => 'No cards found';

  @override
  String get cardNoResultsHint => 'Try a different search term or filter.';

  @override
  String cardRowFeeAmount(String amount) {
    return 'Annual fee $amount';
  }

  @override
  String cardRowFeeLabel(String label) {
    return 'Annual fee $label';
  }

  @override
  String get cardRowFeeNone => 'No annual fee';

  @override
  String get cardRowFeeUnknown => 'Annual fee unknown';

  @override
  String get cardTypeChip => 'Card type';

  @override
  String get cardBenefitChip => 'Benefit';

  @override
  String get cardFilterBar => 'Card filters';

  @override
  String get cardFilterClear => 'Clear all filters';

  @override
  String get cardFailDesc => 'Please try again in a moment.';

  @override
  String get cardBrands => 'Brands';

  @override
  String get cardNoBenefits => 'No registered benefits.';

  @override
  String get categoryManageTitle => 'Categories';

  @override
  String get categorySearchHint => 'Search categories';

  @override
  String get categoryNoResults => 'No matching categories.';

  @override
  String get categoryEmpty => 'No categories yet.';

  @override
  String get categoryAdd => 'Add category';

  @override
  String get categoryAddAction => 'Add';

  @override
  String get recurringAddAction => 'Add';

  @override
  String get presetAddAction => 'Add';

  @override
  String categoryListTitleExpense(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count expense categories',
      one: '1 expense category',
    );
    return '$_temp0';
  }

  @override
  String categoryListTitleIncome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count income categories',
      one: '1 income category',
    );
    return '$_temp0';
  }

  @override
  String get categoryEdit => 'Edit category';

  @override
  String get categoryNameRequired => 'Please enter a name.';

  @override
  String get categoryNameTooLong => 'Name must be 12 characters or fewer.';

  @override
  String get categoryNameDuplicate =>
      'A category with this name already exists in this spot.';

  @override
  String get categoryParent => 'Parent category';

  @override
  String get categoryBudgetExceedTitle => 'Budget exceeded';

  @override
  String categoryBudgetExceedMessage(String parent, String amount) {
    return 'Moving it will put \"$parent\" $amount over budget. Move anyway?';
  }

  @override
  String get categoryMove => 'Move';

  @override
  String get categoryDeleteBlockedTitle => 'Can\'t delete';

  @override
  String categoryDeleteHasChildren(String name) {
    return 'The \"$name\" category has subcategories and cannot be deleted. Clear them first.';
  }

  @override
  String categoryDeleteConfirm(String name) {
    return 'Delete the \"$name\" category?';
  }

  @override
  String get categoryDeleteFailed => 'Couldn\'t delete the category.';

  @override
  String get categorySaveFailed => 'Couldn\'t save the category.';

  @override
  String get categoryMoveTxFailed => 'Couldn\'t move the transactions.';

  @override
  String get categoryReorderFailed =>
      'Couldn\'t change the order. Please try again in a moment.';

  @override
  String get todoSaveFailed => 'Couldn\'t save the to-do.';

  @override
  String get categoryParentMoveHint =>
      'To make it top level, create a new top-level category and move its transactions.';

  @override
  String get categoryMakeRoot => 'Top level';

  @override
  String get categoryNamePlaceholder => 'e.g., Pets, Side income';

  @override
  String get categoryIconLabel => 'Icon';

  @override
  String get categoryLoadFailed => 'Couldn\'t load the categories';

  @override
  String get categoryDeleteMessage =>
      'Recorded transactions stay as they are. Budgets set for this category are deleted too.';

  @override
  String categoryDeleteRecurring(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count recurring transactions that use this category keep being recorded under it.',
      one:
          '1 recurring transaction that uses this category keeps being recorded under it.',
    );
    return '$_temp0';
  }

  @override
  String categoryExpandOf(String name) {
    return '$name subcategories';
  }

  @override
  String categoryMoreOf(String name) {
    return 'More for $name';
  }

  @override
  String categoryDragReorderOf(String name) {
    return 'Reorder $name';
  }

  @override
  String get categoryKindLabel => 'Type';

  @override
  String get categorySubmitAdd => 'Add';

  @override
  String get categoryAddSub => 'Add subcategory';

  @override
  String get authLoginPrompt => 'Sign in with your 그루 account.';

  @override
  String get authSsoLogin => 'Sign in with 그루';

  @override
  String get authLoginFailed => 'Couldn\'t sign in.';

  @override
  String get authLoginAccessDenied =>
      'We couldn\'t verify your sign-in. Sign in again with a 그루 account that can use 그루 담다.';

  @override
  String get authLoginError => 'Couldn\'t complete sign-in.';

  @override
  String get authSecurityNotHttps =>
      'The connection to the sign-in server is not secure.';

  @override
  String get dutchSendRequest => 'Request';

  @override
  String dutchSendRequestOf(String name) {
    return 'Request payment from $name';
  }

  @override
  String get dutchRequestSoon => 'Payment requests are coming soon.';

  @override
  String dutchStepLabel(int step, int total) {
    return 'Step $step / $total';
  }

  @override
  String get dutchInfoTitle => 'Settlement info';

  @override
  String get dutchTitleRequired => 'Please enter a settlement name.';

  @override
  String get dutchAmountRequired => 'Please enter the total amount.';

  @override
  String get dutchNeedOne => 'Add at least one person to split with.';

  @override
  String dutchPaidProgress(int paid, int total) {
    return '$paid/$total paid';
  }

  @override
  String get dutchAllPaid => 'Everyone paid';

  @override
  String dutchPerPersonOf(String amount) {
    return '$amount each';
  }

  @override
  String dutchPerPersonRestOf(String amount, String rest, String name) {
    return '$amount each · $rest extra for $name';
  }

  @override
  String get dutchPayerPaid => 'Paid the bill';

  @override
  String dutchPayerPaidShare(String amount) {
    return 'Paid the bill · share $amount';
  }

  @override
  String dutchShareDone(String amount) {
    return '$amount paid';
  }

  @override
  String dutchShareDue(String amount) {
    return '$amount to send';
  }

  @override
  String get dutchBadgePaid => 'Paid';

  @override
  String get dutchMarkReceived => 'Received';

  @override
  String dutchMarkReceivedOf(String name) {
    return 'Mark $name as received';
  }

  @override
  String get dutchSettleAll => 'All received';

  @override
  String dutchParticipantsHeader(int count) {
    return 'Participants · $count';
  }

  @override
  String get dutchSuggestHeader => 'People you split with before';

  @override
  String get dutchPayerSelect => 'Paid by';

  @override
  String get dutchLoadFailedTitle => 'Couldn\'t load Dutch pay';

  @override
  String get dutchLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get dutchNoReceivable => 'Nothing to receive';

  @override
  String get dutchMarkFailed => 'Couldn\'t mark as received.';

  @override
  String get dutchTitle => 'Dutch pay';

  @override
  String get dutchCreate => 'Create settlement';

  @override
  String get dutchTabActive => 'Active';

  @override
  String get dutchTabPast => 'Done';

  @override
  String get dutchTabFriends => 'Friends';

  @override
  String get dutchEmptyActiveTitle => 'No active settlements';

  @override
  String get dutchEmptyActiveSub => 'Tap + to create a new settlement.';

  @override
  String get dutchEmptyPastTitle => 'No completed settlements';

  @override
  String get dutchEmptyPastSub => 'Finished splits gather here.';

  @override
  String get dutchEmptyFriendsTitle => 'No friends yet';

  @override
  String get dutchEmptyFriendsSub => 'Friends you add to a split gather here.';

  @override
  String get dutchSettleFailed => 'Couldn\'t mark all as received.';

  @override
  String get dutchDeleteFailed => 'Couldn\'t delete the settlement.';

  @override
  String get dutchFollowTitle => 'Update the Dutch pay too?';

  @override
  String dutchFollowBodyOne(String name, String from, String to) {
    return 'The \"$name\" total changes from $from to $to, and shares are split again in the same ratio.';
  }

  @override
  String dutchFollowBodyMany(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The totals of $count Dutch pays from this transaction change to $to, and shares are split again in the same ratio.',
      one:
          'The total of 1 Dutch pay from this transaction changes to $to, and shares are split again in the same ratio.',
    );
    return '$_temp0';
  }

  @override
  String dutchFollowPaidNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This also changes the shares of $count people who already paid.',
      one: 'This also changes the share of 1 person who already paid.',
    );
    return '$_temp0';
  }

  @override
  String get dutchFollowKeep => 'Keep as is';

  @override
  String get dutchFollowUpdate => 'Update';

  @override
  String get dutchFollowFailed => 'Couldn\'t update the Dutch pay.';

  @override
  String get dutchFollowLoadFailed => 'Couldn\'t load Dutch pay.';

  @override
  String get dutchToReceive => 'To receive';

  @override
  String get dutchToSend => 'To send';

  @override
  String dutchFromPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return 'from $_temp0';
  }

  @override
  String dutchToPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return 'to $_temp0';
  }

  @override
  String get dutchPerPersonLabel => 'Per person';

  @override
  String dutchNPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String dutchSettledTogetherCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return 'Settled together $_temp0';
  }

  @override
  String get dutchSettled => 'Settled';

  @override
  String get dutchMe => 'Me';

  @override
  String get dutchPayer => 'Payer';

  @override
  String get dutchNameLabel => 'Settlement name';

  @override
  String get dutchNamePlaceholder => 'e.g. Team dinner';

  @override
  String get dutchPlaceLabel => 'Place';

  @override
  String get dutchPlacePlaceholder => 'Place or merchant';

  @override
  String get dutchTotalLabel => 'Total amount';

  @override
  String get dutchDateLabel => 'Date';

  @override
  String get dutchAddNamePlaceholder => 'Enter a name to add';

  @override
  String get dutchNameAlreadyAdded => 'That name is already added.';

  @override
  String get dutchAdd => 'Add';

  @override
  String get dutchNext => 'Next';

  @override
  String get dutchPrev => 'Back';

  @override
  String get dutchParticipant => 'Participant';

  @override
  String get dutchDeleteTitle => 'Delete Dutch pay';

  @override
  String dutchDeleteConfirm(String title) {
    return 'Delete the \"$title\" Dutch pay? This can\'t be undone.';
  }

  @override
  String get dutchNoName => '(No name)';

  @override
  String get dutchStartTitle => 'Start Dutch pay';

  @override
  String get dutchSplitEqualTitle => '1/N';

  @override
  String get dutchSplitRatioTitle => 'Ratio';

  @override
  String get dutchSplitCustomTitle => 'Custom amount';

  @override
  String get dutchSplitCustomSub => 'Each differently';

  @override
  String get dutchIncludeMyselfOffDesc =>
      'You paid in full, collect only others\' shares';

  @override
  String get expLoadError => 'Couldn\'t load transactions';

  @override
  String get expTransfersLoadError => 'Couldn\'t load the transfers.';

  @override
  String get expTotal => 'Total';

  @override
  String get expFiltering => 'Filtering';

  @override
  String expFilteringBy(String name) {
    return 'Filtering: $name';
  }

  @override
  String expTxCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get expAddShort => 'Add';

  @override
  String expDeleteConfirm(String name) {
    return 'Delete the \"$name\" transaction? The linked asset balance will be adjusted too. This can\'t be undone.';
  }

  @override
  String get expPresetSaveCurrent => 'Save current input';

  @override
  String get expPresetSaveTitle => 'Save as preset';

  @override
  String get expPresetNamePlaceholder => 'e.g. Lunch box';

  @override
  String get presetNameDuplicate => 'A preset with this name already exists.';

  @override
  String get expPayCash => 'Cash';

  @override
  String get expPayCard => 'Card';

  @override
  String get expPayTransfer => 'Bank transfer';

  @override
  String get expPayOther => 'Other';

  @override
  String get expAutoSourceTradeRealized =>
      'Realized P/L from a sale. The amount is calculated from the trade.';

  @override
  String get expAutoSourceTransferInterest =>
      'Interest on a transfer. The amount is calculated from the transfer.';

  @override
  String get expAutoSourceCardCarryover =>
      'This is the unpaid usage you entered when adding the card. Change the amount by editing the card.';

  @override
  String get expAutoSourceDefault =>
      'Created automatically. It disappears when the original is deleted.';

  @override
  String expTopCategorySuffix(String name) {
    return '$name (parent)';
  }

  @override
  String get expIncomeSource => 'Income source';

  @override
  String get expPayee => 'Merchant';

  @override
  String get expIncomeSourcePlaceholder => 'e.g. Salary';

  @override
  String get expPayeePlaceholder => 'e.g. Lunch near the office';

  @override
  String get expIncomeMethod => 'Income method';

  @override
  String get expNone => 'None';

  @override
  String get expDepositAccount => 'Deposit account';

  @override
  String get expAccountCard => 'Account or card';

  @override
  String get expInterest => 'Interest';

  @override
  String get expInterestHint =>
      'The interest portion — debt decreases only by the rest';

  @override
  String expInterestSplit(String principal, String interest) {
    return 'Principal $principal · Interest $interest';
  }

  @override
  String get expMemoPlaceholder => 'e.g. Lunch, dinner';

  @override
  String get expIncomeDetail => 'Income details';

  @override
  String get expExpenseDetail => 'Expense details';

  @override
  String get expTxFallback => 'Transaction';

  @override
  String get expUncategorized => 'Uncategorized';

  @override
  String get expThisMonth => 'This month';

  @override
  String expTimesCount(int count) {
    return '$count×';
  }

  @override
  String get expItem => 'Item';

  @override
  String get expFilterApply => 'Apply filter';

  @override
  String get expPeriodCustom => 'Choose dates';

  @override
  String get expDateRangeError => 'Start date can\'t be after end date.';

  @override
  String get expTxType => 'Transaction type';

  @override
  String get expAmountRange => 'Amount range';

  @override
  String get expMinAmount => 'Min. amount';

  @override
  String get expMaxAmount => 'Max. amount';

  @override
  String get expAddAmount => 'Extra amount';

  @override
  String get expSplitEven => 'Split evenly';

  @override
  String get exportTitle => 'Data export';

  @override
  String get importTitle => 'Data import';

  @override
  String exportShareText(String range) {
    return 'Data export ($range)';
  }

  @override
  String get exportSuccess => 'Exported.';

  @override
  String get exportTypeExpense => 'Transactions';

  @override
  String get exportTypeAsset => 'Assets & accounts';

  @override
  String get exportTypeBudget => 'Budget settings';

  @override
  String get exportTypeCategory => 'Categories';

  @override
  String get exportTypeMemo => 'Memos';

  @override
  String get exportTypeCalendar => 'Calendar events';

  @override
  String get exportTypeTodo => 'To-dos';

  @override
  String get exportFormatCsvDesc => 'Excel · Google Sheets';

  @override
  String get exportFormatExcelDesc => 'Microsoft Excel';

  @override
  String get exportFormatJsonDesc => 'Developers & backup';

  @override
  String get exportPeriodThisMonth => 'This month';

  @override
  String get exportPeriodLastMonth => 'Last month';

  @override
  String get exportPeriodLast3Months => 'Last 3 months';

  @override
  String get exportPeriodThisYear => 'This year';

  @override
  String get exportPeriodCustom => 'Custom';

  @override
  String get exportPeriodTitle => 'Select period';

  @override
  String get exportDateRangeError =>
      'Start date can\'t be later than the end date.';

  @override
  String exportTypesTitle(int count) {
    return 'Data types — $count selected';
  }

  @override
  String get exportTypesDesc =>
      'Choose the data to export. Multiple types are bundled into a ZIP.';

  @override
  String exportCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString';
  }

  @override
  String get exportFormatTitle => 'File format';

  @override
  String get exportMaskLabel =>
      'Hide sensitive info (balance, amount, institution)';

  @override
  String get exportPreview => 'Preview';

  @override
  String get exportRun => 'Export';

  @override
  String get exportEmpty => 'No data to export for this period.';

  @override
  String get fileAttachTitle => 'Attachments';

  @override
  String get fileTooltipGallery => 'Gallery';

  @override
  String get fileTooltipCamera => 'Camera';

  @override
  String get fileTooltipFile => 'File';

  @override
  String fileUploadComplete(String name) {
    return 'Uploaded $name.';
  }

  @override
  String get fileUploadFailed => 'Couldn\'t upload the file.';

  @override
  String get fileDeleteTitle => 'Delete file';

  @override
  String fileDeleteConfirm(String name) {
    return 'Delete \"$name\"? This can\'t be undone.';
  }

  @override
  String get fileDeleteFailed => 'Couldn\'t delete the file.';

  @override
  String get fileLoadError => 'Failed to load attachments';

  @override
  String get fileEmpty => 'No attachments';

  @override
  String get moreGroupMoney => 'Money';

  @override
  String get moreGroupDaily => 'Daily';

  @override
  String get moreGroupPersonal => 'Personalization';

  @override
  String get moreGroupSystem => 'Account & system';

  @override
  String get moreItemStocks => 'Stocks';

  @override
  String get moreItemStats => 'Stats';

  @override
  String get moreItemRecurring => 'Recurring';

  @override
  String get moreItemAccountCard => 'Accounts & cards';

  @override
  String get moreItemCardBenefits => 'Card benefits';

  @override
  String get moreItemDisplay => 'Display settings';

  @override
  String get moreItemAccount => 'Account';

  @override
  String get moreDescExpense => 'Expense · income · transfer';

  @override
  String get moreDescAsset => 'Accounts · cards · investments · debt';

  @override
  String get moreDescStocks => 'Quotes · holdings · watchlist · orders';

  @override
  String get moreDescBudget => 'Monthly budget · per-category limits';

  @override
  String get moreDescSavingGoal => 'Goals · progress';

  @override
  String get moreDescStats => 'Category · trends · compare';

  @override
  String get moreDescRecurring => 'Subscriptions · fixed costs';

  @override
  String get moreDescAccountCard => 'Manage accounts and cards';

  @override
  String get moreDescCalendar => 'Events · recurring · reminders';

  @override
  String get moreDescTodo => 'Due · priority · tags';

  @override
  String get moreDescMemo => 'Category · pin · search';

  @override
  String get moreDescDutchPay => 'Settle · friends · payment requests';

  @override
  String get moreDescCardBenefits => 'Search credit & check cards';

  @override
  String get moreDescCategories => 'Expense · income';

  @override
  String get moreDescPresets => 'Frequently used entries';

  @override
  String get moreDescDisplay => 'Theme · language · currency';

  @override
  String get moreDescSettings => 'All settings menu';

  @override
  String get moreDescNotifications => 'Push · email · do not disturb';

  @override
  String get moreDescExport => 'CSV · Excel · JSON';

  @override
  String get moreDescAccount => 'Profile · security · subscription';

  @override
  String get settingsDescCategory =>
      'Add · edit · delete expense and income categories';

  @override
  String get settingsDescAccountCard => 'Manage accounts and cards';

  @override
  String get settingsDescBudget => 'Monthly budget · per-category limits';

  @override
  String get settingsDescSavingGoal => 'Manage goals and track progress';

  @override
  String get settingsDescRecurring =>
      'Subscriptions · fixed payments · regular income in one place';

  @override
  String get settingsDescPreset => 'Fill frequent entries with a single tap';

  @override
  String get settingsDescTodoTag => 'Manage to-do tag names & colors';

  @override
  String get settingsDescMemoTag => 'Manage memo tag names & colors';

  @override
  String get settingsDescCalendarLabel =>
      'Manage labels shared across all calendars';

  @override
  String get settingsDescCalendarShare =>
      'Create multiple calendars and share with members';

  @override
  String get settingsDescAppearance =>
      'Theme · language · region · default currency';

  @override
  String get settingsDescNotifications =>
      'Payment due and budget overage alerts';

  @override
  String get settingsDescExport => 'Back up data as CSV · Excel · JSON';

  @override
  String get settingsDescAccount => 'Profile · security · logout';

  @override
  String get settingsDescPrivacyPolicy =>
      'Data collected · retention · your rights';

  @override
  String get settingsDescGuide => 'How to use each screen · FAQ';

  @override
  String get moreSearchHint => 'Search menu';

  @override
  String get moreSearchEmpty => 'No results found';

  @override
  String get settingsGroupDataMgmt => 'Data management';

  @override
  String get settingsMenuCategory => 'Categories';

  @override
  String get settingsMenuAccountCard => 'Accounts & cards';

  @override
  String get settingsMenuBudget => 'Budget settings';

  @override
  String get settingsMenuRecurring => 'Recurring';

  @override
  String get settingsMenuPreset => 'Presets';

  @override
  String get settingsGroupTagsLabels => 'Tags · labels';

  @override
  String get settingsGroupShare => 'Sharing';

  @override
  String get settingsMenuCalendarShare => 'Calendars';

  @override
  String get settingsMenuCalendarLabel => 'Calendar labels';

  @override
  String get settingsGroupApp => 'App preferences';

  @override
  String get settingsMenuAppearance => 'Display settings';

  @override
  String get settingsGroupData => 'Data';

  @override
  String get settingsGroupAccount => 'Account';

  @override
  String get settingsMenuAccountMgmt => 'Account management';

  @override
  String get settingsMenuPrivacyPolicy => 'Privacy policy';

  @override
  String get settingsPrivacyOpenFailed =>
      'Couldn\'t open the privacy policy. Please try again in a moment.';

  @override
  String get settingsGroupHelp => 'Help';

  @override
  String get settingsMenuGuide => 'User guide';

  @override
  String get settingsGuideOpenFailed =>
      'Couldn\'t open the user guide. Please try again in a moment.';

  @override
  String get appearanceTitle => 'Display settings';

  @override
  String get appearanceTheme => 'Theme';

  @override
  String get appearanceThemeLight => 'Light';

  @override
  String get appearanceThemeLightDesc => 'Light background';

  @override
  String get appearanceThemeDark => 'Dark';

  @override
  String get appearanceThemeDarkDesc => 'Dark background';

  @override
  String get appearanceThemeSystem => 'System';

  @override
  String get appearanceThemeSystemDesc => 'Follow OS setting';

  @override
  String get hideAmountsTitle => 'Amount hiding';

  @override
  String get hideAmountsSectionDesc =>
      'Pick the cards to hide. You\'ll verify only when you view amounts again.';

  @override
  String get hideAmountsTabAll => 'All';

  @override
  String get hideAmountsSelectAll => 'Select all';

  @override
  String get hideAmountsClearAll => 'Clear all';

  @override
  String hideAmountsScreensCount(int count, int total) {
    return 'Screens to hide · $count / $total';
  }

  @override
  String get hideAmountsSaveFailed => 'Couldn\'t save the amount hiding.';

  @override
  String get hideAmountsSaveFailedToast =>
      'Couldn\'t save the amount hiding. Please try again in a moment.';

  @override
  String get hideAmountsDiscardTitle => 'Leave without saving';

  @override
  String get hideAmountsDiscardBody => 'Your selection will be discarded.';

  @override
  String get hideAmountsDiscardConfirm => 'Leave';

  @override
  String get hideAmountsKindLabel => 'Transaction type';

  @override
  String get hideAmountsKindNote =>
      'Hides amounts of that transaction type on every screen. Hiding income or expense also hides totals and balances.';

  @override
  String get hideAmountsKindHelp => 'Transaction type info';

  @override
  String get hideAmountsTabsLabel => 'Choose screen';

  @override
  String get hideAmountsScreensTitle => 'Screens to hide · ';

  @override
  String get hideCardKindExpense => 'Expense';

  @override
  String get hideCardKindIncome => 'Income';

  @override
  String get hideCardKindTransfer => 'Transfers';

  @override
  String get hideAmountsPageHome => 'Home';

  @override
  String get hideAmountsPageAsset => 'Assets';

  @override
  String get hideAmountsPageLedger => 'Ledger';

  @override
  String get hideAmountsPageStats => 'Stats';

  @override
  String get hideAmountsPageBudget => 'Budget';

  @override
  String get hideAmountsPageStocks => 'Stocks';

  @override
  String get hideAmountsPageDutchpay => 'Dutch pay';

  @override
  String get hideAmountsPageEtc => 'Other';

  @override
  String get hideCardHomeNetWorth => 'Net worth';

  @override
  String get hideCardHomeMonthExpense => 'This month income & spending';

  @override
  String get hideCardHomeCategoryDonut => 'Category donut';

  @override
  String get hideCardHomeBudget => 'Budget progress';

  @override
  String get hideCardHomeTodaySpend => 'Today\'s spending';

  @override
  String get hideCardHomeUpcoming => 'Upcoming payments';

  @override
  String get hideCardAssetNetWorth => 'Net worth & trend';

  @override
  String get hideCardAssetComposition => 'Asset composition';

  @override
  String get hideCardAssetAccounts => 'Accounts & deposits';

  @override
  String get hideCardAssetInvestments => 'Investments';

  @override
  String get hideCardAssetCards => 'Cards';

  @override
  String get hideCardAssetLoans => 'Loans';

  @override
  String get hideCardAssetSavingGoals => 'Saving goals';

  @override
  String get hideCardAssetUpcoming => 'Upcoming payments';

  @override
  String get hideCardAssetDetail => 'Asset details';

  @override
  String get hideCardAssetManage => 'Accounts & cards';

  @override
  String get hideCardLedgerMonthSummary => 'Monthly total';

  @override
  String get hideCardLedgerCalendar => 'Calendar amounts';

  @override
  String get hideCardLedgerTxList => 'Transaction list';

  @override
  String get hideCardLedgerTxDetail => 'Transaction details';

  @override
  String get hideCardStatsCategory => 'Category tab';

  @override
  String get hideCardStatsTrend => 'Trends tab';

  @override
  String get hideCardStatsCompare => 'Compare tab';

  @override
  String get hideCardBudgetHeader => 'Budget summary';

  @override
  String get hideCardBudgetPace => 'Spending pace';

  @override
  String get hideCardBudgetStatus => 'Status';

  @override
  String get hideCardBudgetCategories => 'Budget by category';

  @override
  String get hideCardBudgetCompliance => 'Compliance';

  @override
  String get hideCardBudgetManage => 'Budget settings';

  @override
  String get hideCardStocksSummary => 'Valuation summary';

  @override
  String get hideCardStocksHoldings => 'Holdings';

  @override
  String get hideCardStocksDetail => 'Stock details';

  @override
  String get hideCardDutchpaySummary => 'Dutch pay summary';

  @override
  String get hideCardDutchpaySessions => 'Settlements';

  @override
  String get hideCardEtcSearch => 'Search results';

  @override
  String get hideCardEtcRecurring => 'Recurring';

  @override
  String get hideCardEtcPreset => 'Presets';

  @override
  String get appearanceRegion => 'Region';

  @override
  String get appearanceRegionDesc =>
      'Days for \'today\' and statistics are calculated in this region. On-screen times follow your device\'s time zone.';

  @override
  String get appearanceCurrency => 'Default currency';

  @override
  String get appearanceCurrencyKrw => 'South Korean won';

  @override
  String get appearanceCurrencyUsd => 'US dollar';

  @override
  String get appearanceCurrencyEur => 'Euro';

  @override
  String get appearanceCurrencyJpy => 'Japanese yen';

  @override
  String get appearanceCurrencyDesc =>
      'New assets and transactions start with this currency.';

  @override
  String get appearanceRegionLoadError => 'Couldn\'t load the region';

  @override
  String get appearanceCurrencyLoadError =>
      'Couldn\'t load the default currency';

  @override
  String get appearanceSaveFailed =>
      'Couldn\'t change the setting. Please try again in a moment.';

  @override
  String get passwordChanged => 'Changed your password.';

  @override
  String get passwordChangeFailed =>
      'Couldn\'t change your password. Please try again in a moment.';

  @override
  String get passwordCurrent => 'Current password';

  @override
  String get passwordChangeDescription =>
      'Verify your current password and set a new one';

  @override
  String get passwordCurrentInvalid => 'That current password doesn\'t match';

  @override
  String get passwordNew => 'New password';

  @override
  String get passwordNewConfirm => 'Confirm new password';

  @override
  String get passwordMismatch => 'New passwords do not match';

  @override
  String get passwordMatched => 'New passwords match';

  @override
  String get passwordRuleLength => 'At least 8 characters';

  @override
  String get passwordRuleSpecial => 'At least 1 special character';

  @override
  String get passwordSameAsCurrent =>
      'New password must be different from the current one';

  @override
  String get passwordChangeAction => 'Save';

  @override
  String get accountTitle => 'Account';

  @override
  String get accountDefaultName => 'User';

  @override
  String accountJoined(String date) {
    return 'Joined $date';
  }

  @override
  String get accountEditComingSoon => 'Profile editing is coming soon.';

  @override
  String get accountSecurity => 'Security';

  @override
  String get accountPasswordDesc => 'Change it regularly to stay secure';

  @override
  String get accountTwoFa => 'Two-factor authentication';

  @override
  String get accountDevices => 'Signed-in devices';

  @override
  String get accountCurrentDevice => 'Current device';

  @override
  String get devicesTitle => 'Signed-in devices';

  @override
  String get devicesIntro =>
      'These devices are signed in to your account. Log out any you don\'t recognize.';

  @override
  String get devicesCurrent => 'Current device';

  @override
  String get devicesUnknown => 'Unknown device';

  @override
  String devicesLastUsed(String when) {
    return 'Last used $when';
  }

  @override
  String get devicesEmpty => 'No devices are signed in';

  @override
  String get devicesLoadError => 'Couldn\'t load your devices';

  @override
  String get devicesLoadErrorHint => 'Please try again in a moment.';

  @override
  String devicesLogoutLabel(String device) {
    return 'Log out of $device';
  }

  @override
  String get devicesLogoutFailed => 'Couldn\'t log out.';

  @override
  String get devicesLogout => 'Log out';

  @override
  String devicesLogoutTitle(String device) {
    return 'Log out of $device';
  }

  @override
  String get devicesLogoutConfirm => 'It will need to sign in again.';

  @override
  String get devicesLogoutAll => 'Log out all devices';

  @override
  String get devicesLogoutAllTitle => 'Log out of all devices';

  @override
  String get devicesLogoutAllConfirm =>
      'This device will be logged out too. You\'ll need to sign in again.';

  @override
  String get accountConnected => 'Linked accounts';

  @override
  String get accountNotConnected => 'Not connected';

  @override
  String get accountConnect => 'Connect';

  @override
  String get accountLinked => 'Connected';

  @override
  String get accountDisconnect => 'Disconnect';

  @override
  String get accountProvidersError => 'Couldn\'t load the connection status';

  @override
  String get accountLinkError => 'Couldn\'t connect the account.';

  @override
  String get accountUnlinkError => 'Couldn\'t disconnect the account.';

  @override
  String accountLinkedToast(String name) {
    return 'Connected the $name account.';
  }

  @override
  String linkReauthTitle(String name) {
    return 'Connect your $name account';
  }

  @override
  String linkReauthIntro(String name) {
    return 'To connect your $name account, we need to confirm it\'s you.';
  }

  @override
  String get linkReauthConfirm => 'Connect';

  @override
  String get linkReauthFailed =>
      'Couldn\'t confirm it\'s you. Please try again in a moment.';

  @override
  String get linkReauthStartFailed =>
      'Couldn\'t connect the account. Please confirm it\'s you again.';

  @override
  String unlinkReauthTitle(String name) {
    return 'Disconnect your $name account';
  }

  @override
  String unlinkReauthIntro(String name) {
    return 'To disconnect your $name account, we need to confirm it\'s you.';
  }

  @override
  String get unlinkReauthConfirm => 'Disconnect';

  @override
  String get unlinkReauthFailed =>
      'Couldn\'t disconnect the account. Please confirm it\'s you again.';

  @override
  String get accountUnlinkedToast => 'Disconnected the Google account.';

  @override
  String get accountSecuritiesDesc =>
      'Connect API keys for Toss, Namu, and more';

  @override
  String get accountBilling => 'Subscription & billing';

  @override
  String accountNextBilling(String date) {
    return 'Next billing $date · ';
  }

  @override
  String get accountProActive => 'Pro active';

  @override
  String get accountProPromo => 'Securities investing is Pro-only · start now';

  @override
  String get accountManage => 'Account management';

  @override
  String get accountLogoutDesc => 'This device only';

  @override
  String get accountWithdraw => 'Stop using 그루 담다';

  @override
  String get accountWithdrawDesc => 'Cannot be undone';

  @override
  String accountAppVersion(String version) {
    return 'App version $version';
  }

  @override
  String get accountAppVersionLatest => 'Up to date';

  @override
  String accountAppVersionUpdate(String version) {
    return 'New version $version';
  }

  @override
  String get accountLogoutConfirm => 'Log out of this device?';

  @override
  String get accountWithdrawTitle => 'Stop using 그루 담다';

  @override
  String get withdrawIntro =>
      'Stopping 그루 담다 signs you out immediately and cannot be undone.';

  @override
  String withdrawImpactCalendarsOwned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count calendars',
      one: '1 calendar',
    );
    return '$_temp0 you created will be deleted';
  }

  @override
  String withdrawImpactCalendarMemberships(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count calendars',
      one: '1 calendar',
    );
    return 'You will be removed from $_temp0 you joined';
  }

  @override
  String withdrawImpactDutchPaysOwned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settlements',
      one: '1 settlement',
    );
    return '$_temp0 you created will be deleted';
  }

  @override
  String withdrawImpactDutchPayParticipations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settlements',
      one: '1 settlement',
    );
    return 'You will appear as \"a former member\" in $_temp0 you joined';
  }

  @override
  String get withdrawIrreversibleTitle => 'This cannot be undone';

  @override
  String get withdrawIrreversibleRejoin =>
      'You cannot sign up again with the same ID or email address.';

  @override
  String get withdrawIrreversibleData =>
      'You will not be able to see your records again.';

  @override
  String get withdrawDataRetention =>
      'Your records are kept and then destroyed under our privacy policy. Export anything you need before you stop.';

  @override
  String get withdrawReasonLabel => 'Why are you leaving?';

  @override
  String get withdrawReasonPlaceholder =>
      'Tell us and we will do better next time';

  @override
  String get withdrawNext => 'Continue';

  @override
  String get withdrawConfirm => 'Stop using 그루 담다';

  @override
  String get withdrawReauthIntro => 'Just once more, let us confirm it is you.';

  @override
  String get withdrawUseEmailCode => 'No password? Get a code by email';

  @override
  String get withdrawUsePassword => 'Use my password instead';

  @override
  String get withdrawCodeLabel => 'Verification code';

  @override
  String get withdrawCodePlaceholder => '6 digits';

  @override
  String get withdrawSendCode => 'Send code';

  @override
  String get withdrawResendCode => 'Send again';

  @override
  String get withdrawCodeSent => 'We sent a code to your email.';

  @override
  String get withdrawFailed =>
      'Couldn\'t stop your 그루 담다 account. Please try again in a moment.';

  @override
  String get withdrawBlockedSubscription =>
      'You still have an active subscription, so you cannot stop using 그루 담다 yet.';

  @override
  String withdrawBlockedSubscriptionUntil(String date) {
    return 'Your subscription runs until $date, so you cannot stop using 그루 담다 yet.';
  }

  @override
  String get withdrawBlockedOther =>
      'Your account cannot be stopped right now.';

  @override
  String get withdrawBlockedHint =>
      'Cancel your subscription first — you can stop using 그루 담다 once the paid period ends.';

  @override
  String withdrawBlockedSharedCalendar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shared calendars',
      one: '1 shared calendar',
    );
    return 'You own $_temp0 with other members, so you cannot stop using 그루 담다 yet.';
  }

  @override
  String get withdrawBlockedSharedCalendarHint =>
      'In Calendars, hand over ownership to another member and leave — then you can stop using 그루 담다.';

  @override
  String get splashCheckFailedTitle => 'Can\'t connect';

  @override
  String get splashServerFailedTitle => 'Can\'t connect to the server';

  @override
  String get splashServerFailedDesc => 'Please try again in a moment.';

  @override
  String get withdrawnTitle => 'Your 그루 담다 account is closed';

  @override
  String get withdrawnBody =>
      'Thank you for using 그루 담다. Remaining data is kept and then destroyed under our privacy policy.';

  @override
  String get withdrawnToLogin => 'Go to sign in';

  @override
  String get withdrawCodeDescription =>
      'Enter it within 10 minutes · after 5 wrong tries, request a new one.';

  @override
  String get withdrawCodeIncomplete => 'Enter the 6-digit verification code.';

  @override
  String get withdrawCodeWrong =>
      'The code is wrong or has expired. Check it or request a new one.';

  @override
  String withdrawResendCooldown(int seconds) {
    return 'Send again ($seconds sec)';
  }

  @override
  String get withdrawBusy => 'Closing your account';

  @override
  String get withdrawLoadFailedTitle => 'Couldn\'t load your account details';

  @override
  String get sheetLeaveTitle => 'Your changes will be lost';

  @override
  String get sheetLeaveDescription =>
      'If you leave, what you entered won\'t be saved.';

  @override
  String get sheetLeaveStay => 'Keep editing';

  @override
  String get sheetLeaveLeave => 'Leave';

  @override
  String get notiSettings => 'Notification settings';

  @override
  String get notiSettingsLoadError => 'Couldn\'t load notification settings';

  @override
  String get notiKindTitle => 'Notification types';

  @override
  String get notiPayment => 'Payment alerts';

  @override
  String get notiPaymentDesc => 'Notify the day before and on the payment day';

  @override
  String notiBudgetDesc(int threshold) {
    return 'Category budget reaches $threshold% · 100%';
  }

  @override
  String get notiAutoRecord => 'Auto-record alerts';

  @override
  String get notiAutoRecordDesc =>
      'When a recurring transaction is auto-recorded';

  @override
  String get notiDutchPay => 'Dutch pay alerts';

  @override
  String get notiDutchPayDesc => 'Payment requests / settlement complete';

  @override
  String get notiCalendarDesc => '15 minutes before a calendar event';

  @override
  String get notiWeeklyReport => 'Weekly report';

  @override
  String get notiWeeklyReportDesc => 'Every Monday at 9 AM';

  @override
  String get notiMonthlyReport => 'Monthly report';

  @override
  String get notiMonthlyReportDesc => 'On the 1st of each month at 9 AM';

  @override
  String get notiPush => 'Push notifications';

  @override
  String get notiPushOn => 'All notifications are enabled';

  @override
  String get notiPushOff => 'Notifications are off';

  @override
  String get notiThresholdTitle => 'Budget alert threshold';

  @override
  String get notiQuietTitle => 'Do not disturb hours';

  @override
  String get notiQuietToggle => 'Use do not disturb';

  @override
  String get notiQuietToggleDesc => 'Auto-mute during a set time range';

  @override
  String get notiQuietStart => 'Start';

  @override
  String get notiQuietEnd => 'End';

  @override
  String get notiSoundTitle => 'Sound & vibration';

  @override
  String get notiSound => 'Notification sound';

  @override
  String get notiSoundDesc => 'In-app notification sound';

  @override
  String get notiSoundChime => 'Chime';

  @override
  String get notiSoundDefault => 'Default';

  @override
  String get notiSoundNone => 'Silent';

  @override
  String get notiVibration => 'Vibration';

  @override
  String get notiVibrationDesc => 'Vibrate with notifications on mobile';

  @override
  String get notiEmailTitle => 'Email notifications';

  @override
  String get notiEmailToggle => 'Receive emails';

  @override
  String get notiEmailNone => 'No email registered';

  @override
  String get notiEmailFreq => 'Frequency';

  @override
  String get notiEmailDaily => 'Daily';

  @override
  String get notiEmailWeekly => 'Weekly';

  @override
  String get notiEmailMonthly => 'Monthly';

  @override
  String get presetManageTitle => 'Presets';

  @override
  String get presetDetailTitle => 'Preset detail';

  @override
  String get presetTypeLabel => 'Type';

  @override
  String get presetDeleteConfirm =>
      'Transactions already recorded stay as they are. This can\'t be undone.';

  @override
  String get presetDeleteFailed => 'Couldn\'t delete the preset.';

  @override
  String get presetSortUsed => 'Frequent';

  @override
  String get presetSortRecent => 'Recent';

  @override
  String get presetSortName => 'By name';

  @override
  String presetListTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count presets',
      one: '1 preset',
    );
    return '$_temp0';
  }

  @override
  String presetUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uses',
      one: '1 use',
    );
    return '$_temp0';
  }

  @override
  String get presetSortLabel => 'Sort';

  @override
  String get presetLoadFailed => 'Couldn\'t load presets';

  @override
  String get presetCategoryLoadFailed => 'Couldn\'t load categories';

  @override
  String presetDeleteConfirmTitle(String name) {
    return 'Delete the \"$name\" preset?';
  }

  @override
  String get presetNoteFixed => 'Fixed amount';

  @override
  String presetNoteUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return 'Used $_temp0';
  }

  @override
  String get presetNoteUnused => 'Not used yet';

  @override
  String presetNoteLast(int month, int day, String monthDay) {
    return 'Last used $monthDay';
  }

  @override
  String get presetFixedOn => 'On';

  @override
  String get presetFixedOff => 'Off';

  @override
  String get presetNameRequired => 'Enter a name.';

  @override
  String get presetNameTooLong =>
      'Keep the preset name to 12 characters or fewer.';

  @override
  String get presetCategoryRequired => 'Choose a category.';

  @override
  String get presetFromRequired => 'Choose the sending account.';

  @override
  String get presetToRequired => 'Choose the receiving account.';

  @override
  String get presetSaveFailed =>
      'Couldn\'t save. Please try again in a moment.';

  @override
  String get presetAmountLabel => 'Amount';

  @override
  String get presetFeeLabel => 'Fee';

  @override
  String get presetAmountBlank => 'Left blank';

  @override
  String get presetAmountHint =>
      'If left blank, you enter the amount when you load it.';

  @override
  String get presetMemoPlaceholder => 'Optional';

  @override
  String get presetInterestTooLarge =>
      'Interest can\'t be more than the amount.';

  @override
  String presetSelectOf(String field) {
    return 'Select $field';
  }

  @override
  String presetNoneOf(String field) {
    return 'No $field';
  }

  @override
  String get presetMemoNone => 'No memo';

  @override
  String get presetNoAccount => 'No account or card';

  @override
  String get presetNoPayment => 'No payment method';

  @override
  String get presetNoCategoryOfKind => 'There are no categories of this type.';

  @override
  String get presetFromAccount => 'Sending account';

  @override
  String get presetToAccount => 'Receiving account';

  @override
  String get presetPickTitle => 'Choose a preset';

  @override
  String get presetSearch => 'Search presets';

  @override
  String get presetAdd => 'Add preset';

  @override
  String get presetAmountEmpty => 'No amount';

  @override
  String get presetNoCategory => 'No category';

  @override
  String get presetEmptyTitle => 'No saved presets';

  @override
  String get presetEmptyDesc =>
      'Save frequent entries (lunch, transit, etc.) and fill the category, account, and details with one tap when adding an entry.';

  @override
  String get presetEditTitle => 'Edit preset';

  @override
  String get presetSubmitAdd => 'Add';

  @override
  String get presetName => 'Preset name';

  @override
  String get presetMerchant => 'Default details';

  @override
  String get presetMerchantPlaceholder => 'e.g. Office lunch box';

  @override
  String get presetAssetCard => 'Account or card';

  @override
  String get recurringDeleteTitle => 'Delete recurring transaction';

  @override
  String recurringDeleteConfirm(String name) {
    return 'Delete the \"$name\" recurring setting? Already-recorded transactions remain. This can\'t be undone.';
  }

  @override
  String get recurringAdd => 'Add';

  @override
  String recurringCount(int count) {
    return '$count';
  }

  @override
  String get recurringAddTitle => 'Add recurring transaction';

  @override
  String get recurringEditTitle => 'Edit recurring transaction';

  @override
  String get recurringMerchant => 'Merchant';

  @override
  String get recurringAssetCard => 'Account or card';

  @override
  String get savingGoalFailTitle => 'Couldn\'t load the saving goals';

  @override
  String get savingGoalOverallProgress => 'Overall progress';

  @override
  String get savingGoalListTitle => 'Goals';

  @override
  String savingGoalListCount(int n) {
    return 'Goals · $n';
  }

  @override
  String get savingGoalAddAction => 'Add goal';

  @override
  String get savingGoalNoDeadline => 'No deadline';

  @override
  String get savingGoalCurrentLabel => 'Amount saved';

  @override
  String get savingGoalIconLabel => 'Icon';

  @override
  String get savingGoalEmptyTitle => 'No savings goals yet';

  @override
  String get savingGoalEmptyDesc =>
      'Create a goal to track how much you\'ve saved and how long is left.';

  @override
  String get savingGoalAchieved => 'Achieved';

  @override
  String get savingGoalAdd => 'Add saving goal';

  @override
  String get savingGoalSaveFailed => 'Couldn\'t save the saving goal.';

  @override
  String get savingGoalFirstContributeFailed =>
      'Created the goal, but couldn\'t record the first deposit.';

  @override
  String get savingGoalEdit => 'Edit saving goal';

  @override
  String get savingGoalSubmitAdd => 'Add';

  @override
  String savingGoalDeleteTitle(String title) {
    return 'Delete the \"$title\" goal?';
  }

  @override
  String get savingGoalDeleteConfirm => 'This can\'t be undone.';

  @override
  String get savingGoalDeleteFailed => 'Couldn\'t delete the saving goal.';

  @override
  String get savingGoalNameLabel => 'Goal name';

  @override
  String get savingGoalNameHint => 'e.g. Trip to Europe';

  @override
  String get savingGoalNameDuplicate => 'A goal with this name already exists.';

  @override
  String get savingGoalAmountLabel => 'Target amount';

  @override
  String get savingGoalDeadlineLabel => 'Target date';

  @override
  String get savingGoalDeadlineHint => 'None';

  @override
  String get savingGoalColorLabel => 'Color';

  @override
  String get savingGoalErrName => 'Enter a goal name.';

  @override
  String savingGoalErrNameTooLong(int max) {
    return 'Goal name can be up to $max characters.';
  }

  @override
  String get savingGoalErrAmount => 'Enter the target amount.';

  @override
  String get savingGoalErrAmountTooLarge =>
      'Target amount can be up to ₩10,000,000,000.';

  @override
  String get savingGoalErrCurrentExceeds =>
      'The amount saved can\'t be more than the target amount.';

  @override
  String get savingGoalDeadlineClear => 'Clear target date';

  @override
  String get searchAdvancedFilter => 'Advanced filter';

  @override
  String get searchAdvancedOn => 'Advanced filter, applied';

  @override
  String get searchHeading => 'Search';

  @override
  String get searchHint => 'Search transactions';

  @override
  String get searchTypeGroup => 'Transaction type';

  @override
  String get searchBadAmount => 'Make the minimum smaller than the maximum';

  @override
  String get searchFailed => 'Search failed';

  @override
  String get searchFailedDesc => 'Please try again in a moment.';

  @override
  String get searchEmptyHint => 'Search by keyword, merchant, or memo';

  @override
  String get searchNoResults => 'No results';

  @override
  String get statsTabTrend => 'Trends';

  @override
  String get statsTabCompare => 'Compare';

  @override
  String get statsThisQuarter => 'This quarter';

  @override
  String get statsThisYear => 'This year';

  @override
  String get statsCustomPeriod => 'Selected period';

  @override
  String get statsLastMonth => 'Last month';

  @override
  String get statsLastQuarter => 'Last quarter';

  @override
  String get statsLastYear => 'Last year';

  @override
  String get statsPrevPeriod => 'Previous period';

  @override
  String statsMomMonth(String prev) {
    return 'vs. $prev';
  }

  @override
  String get statsDailyAvg => 'Daily average';

  @override
  String get statsMonthlyAvg => 'Monthly average';

  @override
  String get statsPeriodPickerTitle => 'Select period';

  @override
  String get statsNoData => 'No data';

  @override
  String get statsNoDataShort => 'No data';

  @override
  String get statsUnassigned => 'Unassigned';

  @override
  String statsCategoryDetail(String name) {
    return '$name detail';
  }

  @override
  String statsPeriodSpending(String period) {
    return '$period spending';
  }

  @override
  String get statsSpendingByCategory => 'Spending by category';

  @override
  String get statsNoCategoryData => 'No category data';

  @override
  String get statsTopMerchantsTitle => 'Top 5 merchants';

  @override
  String get statsNoMerchantData => 'No merchant data';

  @override
  String get statsNoName => '(No name)';

  @override
  String get statsTimeMorning => 'Morning';

  @override
  String get statsTimeLunch => 'Lunch';

  @override
  String get statsTimeAfternoon => 'Afternoon';

  @override
  String get statsTimeEvening => 'Evening';

  @override
  String get statsTimeLateNight => 'Late night';

  @override
  String get statsTimeDawn => 'Dawn';

  @override
  String get statsPatternTitle => 'Spending pattern by day & time';

  @override
  String get statsPatternDesc =>
      'Darker cells mean more spending in that time slot (unit: KRW)';

  @override
  String statsTooFewTx(String period) {
    return 'Too few transactions in $period';
  }

  @override
  String get statsLegendLow => 'Low';

  @override
  String get statsLegendHigh => 'High';

  @override
  String get statsTotalPrefix => 'Total';

  @override
  String statsDaysTotal(int days) {
    return '$days-day total';
  }

  @override
  String statsMomCalculating(String prev) {
    return 'Calculating vs. $prev…';
  }

  @override
  String statsMomUnavailable(String prev) {
    return 'No comparison with $prev';
  }

  @override
  String get statsTopCategory => 'Top spending category';

  @override
  String get statsTopMerchant => 'Top merchant';

  @override
  String get statsIncomeExpenseTrend => 'Income & expense trend';

  @override
  String get statsNoTrendData => 'No trend data';

  @override
  String get statsAvgIncome => 'Avg. income';

  @override
  String get statsAvgExpense => 'Avg. expense';

  @override
  String get statsNetSavings => 'Net savings';

  @override
  String get statsAvgSavings => 'Avg. savings';

  @override
  String get statsSavingsRate => 'Savings rate';

  @override
  String statsSavingsInsight(String pct) {
    return 'You\'re saving $pct of your average income';
  }

  @override
  String get statsSavingsNoIncome =>
      'No income, so there\'s no savings rate to show';

  @override
  String get statsDailyNetSavings => 'Daily net savings';

  @override
  String get statsMonthlyNetSavings => 'Monthly net savings';

  @override
  String get statsCatTrendTitle => 'Top categories over time';

  @override
  String get statsCatTrendTop3 => 'Top 3 spending';

  @override
  String get statsIncomeMinusExpense => 'Income − Expense';

  @override
  String statsNoDataFor(String period) {
    return 'No data for $period';
  }

  @override
  String get statsCategoryDelta => 'Change by category';

  @override
  String get statsSortByChange => 'Largest change';

  @override
  String get statsNoCompareData => 'No data to compare';

  @override
  String get statsWeekdayTitle => 'Spending by weekday';

  @override
  String statsWeekdayInsightDown(String prev, String day, String amount) {
    return '$day spending dropped by $amount vs. $prev.';
  }

  @override
  String statsWeekdayInsightUp(String prev, String day, String amount) {
    return '$day spending rose by $amount vs. $prev.';
  }

  @override
  String statsWeekdayInsightSame(String prev) {
    return 'Similar to $prev.';
  }

  @override
  String statsVsLastPrefix(String prev) {
    return 'You spent';
  }

  @override
  String get statsVsLastDirLess => 'less';

  @override
  String get statsVsLastDirMore => 'more';

  @override
  String statsVsLastSuffix(String prev) {
    return 'than $prev';
  }

  @override
  String get statsCompareDailyAvg => 'Daily average';

  @override
  String get statsCompareTxCount => 'Transactions';

  @override
  String get statsComparePerTx => 'Per transaction';

  @override
  String statsCountValue(int count) {
    return '$count';
  }

  @override
  String get stocksChartLoadFailed => 'Couldn\'t load the chart';

  @override
  String get stocksSearch => 'Search stocks';

  @override
  String get stocksSearchPlaceholder => 'Search stocks';

  @override
  String stocksSearchNoResults(String query) {
    return 'No results for \'$query\'';
  }

  @override
  String get stocksTabHoldings => 'Holdings';

  @override
  String get stocksTabWatch => 'Watchlist';

  @override
  String get stocksTabDiscover => 'Discover';

  @override
  String get stocksNoHoldings => 'No holdings yet';

  @override
  String get stocksRange1d => '1D';

  @override
  String get stocksRange1w => '1W';

  @override
  String get stocksRange1m => '1M';

  @override
  String get stocksRange3m => '3M';

  @override
  String get stocksRange1y => '1Y';

  @override
  String stocksUnitCount(int count) {
    return '$count';
  }

  @override
  String stocksSharesUnit(String qty, num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$qty shares',
      one: '$qty share',
    );
    return '$_temp0';
  }

  @override
  String get stocksTradingSuspended => 'Suspended';

  @override
  String get stocksTradingNormal => 'Normal';

  @override
  String get stocksWarningLiquidationTrading => 'Liquidation trading';

  @override
  String get stocksWarningOverheated => 'Overheated';

  @override
  String get stocksWarningShortTermOverheat => 'Short-term overheat';

  @override
  String get stocksWarningExcessiveRise => 'Excessive rise';

  @override
  String get stocksWarningInvestmentWarning => 'Investment warning';

  @override
  String get stocksWarningInvestmentRisk => 'Investment risk';

  @override
  String get stocksWarningInvestmentCaution => 'Investment caution';

  @override
  String get stocksWarningVi => 'Volatility interruption';

  @override
  String get stocksWarningViStatic => 'Static VI';

  @override
  String get stocksWarningViDynamic => 'Dynamic VI';

  @override
  String get stocksWarningStockWarrants => 'Stock warrants';

  @override
  String get stocksWarningAdministrative => 'Administrative issue';

  @override
  String get stocksWarningAdjustmentOfShares => 'Share adjustment';

  @override
  String get stocksNoWatchlist => 'No watchlist stocks yet';

  @override
  String get stocksDetailTitle => 'Stock details';

  @override
  String get stocksMarketHoliday => 'Holiday';

  @override
  String stocksMarketTrading(String time) {
    return 'Open · $time';
  }

  @override
  String stocksMarketOpensAt(String time) {
    return 'Opens $time';
  }

  @override
  String get stocksMarketClosed => 'Closed';

  @override
  String get stocksMarketKr => 'Domestic';

  @override
  String get stocksMarketUs => 'US';

  @override
  String get stocksMyEval => 'My portfolio value';

  @override
  String get stocksPurchaseAmount => 'Cost basis';

  @override
  String get stocksHoldingsLabel => 'Holdings';

  @override
  String get stocksExchangeRate => 'Exchange rate (USD)';

  @override
  String get stocksSell => 'Sell';

  @override
  String get stocksBuy => 'Buy';

  @override
  String get stocksFeeUs =>
      'US stock trading fee 0.1% · FX fee applies separately';

  @override
  String get stocksFeeKr =>
      'Domestic stock trading free (until Jun 2026) · then KRX 0.015% / NXT 0.014%';

  @override
  String get stocksEvalAmount => 'Market value';

  @override
  String get stocksEvalPnl => 'Unrealized P&L';

  @override
  String get stocksQuantityHeld => 'Quantity held';

  @override
  String get stocksReturnRate => 'Return';

  @override
  String get stocksDayPnl => 'Daily P&L';

  @override
  String get stocksAvgPrice => 'Average price';

  @override
  String get stocksFeesTax => 'Fees & taxes';

  @override
  String get stocksSellable => 'Sellable';

  @override
  String get stocksMyHoldings => 'My holdings';

  @override
  String get stocksMarket => 'Market';

  @override
  String get stocksInstrumentType => 'Instrument type';

  @override
  String get stocksInstrumentStock => 'Stock';

  @override
  String get stocksCurrency => 'Currency';

  @override
  String get stocksMarketCap => 'Market cap';

  @override
  String get stocksUpperLimit => 'Upper limit';

  @override
  String get stocksLowerLimit => 'Lower limit';

  @override
  String get stocksListingDate => 'Listing date';

  @override
  String get stocksSharesOutstanding => 'Shares outstanding';

  @override
  String get stocksTradingStatus => 'Trading status';

  @override
  String get stocksBasicInfo => 'Basic info';

  @override
  String get stocksBidVolume => 'Bid volume';

  @override
  String get stocksAskVolume => 'Ask volume';

  @override
  String get stocksGainers => 'Top gainers';

  @override
  String get stocksLosers => 'Top losers';

  @override
  String get stocksVolume => 'Volume';

  @override
  String get stocksOrderbookLoading => 'Loading order book…';

  @override
  String get stocksOrderbookEmpty => 'No order book data';

  @override
  String get stocksTradesLoading => 'Loading trades…';

  @override
  String get stocksTradesEmpty => 'No trades';

  @override
  String get stocksOrderbook => 'Order book';

  @override
  String get stocksTrades => 'Trades';

  @override
  String get stocksTradeTime => 'Time';

  @override
  String get stocksTradePrice => 'Price';

  @override
  String get stocksTradeVolume => 'Volume';

  @override
  String get stocksDailyPrices => 'Daily prices';

  @override
  String get stocksDailyPricesLoading => 'Loading daily prices…';

  @override
  String get stocksDailyPricesEmpty => 'No daily prices';

  @override
  String get stocksSearchHint =>
      'Stock name or code (KR + US · CN · JP · HK · VN)';

  @override
  String get stocksPriceUnavailable =>
      'Price unavailable via Toss (KR · US only)';

  @override
  String get stocksRankingLoading => 'Loading rankings';

  @override
  String get stocksRankingEmpty => 'No rankings yet';

  @override
  String get stocksWatchDefaultGroupName => 'Watchlist';

  @override
  String get stocksWatchGroupAdd => 'Add group';

  @override
  String get stocksWatchGroupRename => 'Rename group';

  @override
  String get stocksWatchGroupDelete => 'Delete group';

  @override
  String get stocksWatchGroupNamePlaceholder => 'Group name';

  @override
  String get stocksWatchGroupSaveFail => 'Couldn\'t save the group.';

  @override
  String get stocksWatchAddFail =>
      'Couldn\'t add it to your watchlist. Please try again in a moment.';

  @override
  String get stocksWatchGroupDeleteFail => 'Couldn\'t delete the group.';

  @override
  String get stocksWatchGroupDeleteFailNoRetry =>
      'Couldn\'t delete the group. Please try again in a moment.';

  @override
  String get stocksWatchRemoveFail =>
      'Couldn\'t remove it from your watchlist. Please try again in a moment.';

  @override
  String get stocksMarketToggleKr => 'KR';

  @override
  String get stocksMarketToggleUs => 'US';

  @override
  String get todoAdd => 'Add to-do';

  @override
  String get todoEditTitle => 'Edit to-do';

  @override
  String get todoDeleteTitle => 'Delete to-do';

  @override
  String todoDeleteConfirm(String title) {
    return 'Delete the \"$title\" to-do? This can\'t be undone.';
  }

  @override
  String get todoTitlePlaceholder => 'Write a to-do';

  @override
  String get todoTitleRequired => 'Title is required.';

  @override
  String get todoDueDate => 'Due date';

  @override
  String get todoTag => 'Tag';

  @override
  String get todoTagSelect => 'Select tag';

  @override
  String get todoTagNone => 'No tag';

  @override
  String get todoPriorityLabel => 'Priority';

  @override
  String get todoPriorityImportant => 'High';

  @override
  String get todoPriorityRelaxed => 'Low';

  @override
  String get todoContentLabel => 'Note';

  @override
  String get todoContentPlaceholder =>
      'e.g. # Heading / **bold** / - item / - [ ] check';

  @override
  String get todoEditMode => 'Edit';

  @override
  String get todoPreview => 'Preview';

  @override
  String get todoNoContent => 'None';

  @override
  String get todoNewTag => 'Add tag';

  @override
  String get todoTagNamePlaceholder => 'Tag name';

  @override
  String get todoDeleteTagTitle => 'Delete tag';

  @override
  String todoDeleteTagConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to-dos',
      one: '1 to-do',
    );
    return 'Deleting \"$name\" will leave $_temp0 using it untagged. This can\'t be undone.';
  }

  @override
  String get todoDeleteFailed => 'Couldn\'t delete the to-do.';

  @override
  String get todoLoadError => 'Couldn\'t load your to-dos';

  @override
  String get todoTagLoadError => 'Couldn\'t load tags';

  @override
  String get subManageTitle => 'Subscription';

  @override
  String get subUsingPro => 'On 담다 Pro';

  @override
  String get subUsingFree => 'On the Free plan';

  @override
  String subNextBilling(String date, String amount) {
    return 'Next billing $date · $amount';
  }

  @override
  String subProUntil(String date) {
    return 'Access until $date';
  }

  @override
  String get subFreeLockedDesc =>
      'Securities link and real-time quotes are locked';

  @override
  String get subSpotlightDesc =>
      'Securities investing is Pro-only. Real-time quotes and order book, domestic and overseas ticker search, watchlists, and holding P&L — subscribe to Pro and the Stocks tab opens right away.';

  @override
  String get subCycleMonthly => 'Monthly';

  @override
  String get subCycleYearly => 'Yearly';

  @override
  String get subCycleLabel => 'Billing cycle';

  @override
  String subCycleYearlyOff(int pct) {
    return 'Yearly $pct% off';
  }

  @override
  String subYearlyPerMonth(String amount, int pct) {
    return '≈ $amount/mo · Save $pct%';
  }

  @override
  String get subMonthlyBilling => 'Billed monthly';

  @override
  String get subFeatureCompare => 'Feature comparison';

  @override
  String get subCurrentPlan => 'Current plan';

  @override
  String get subFreeCaption => 'Basic ledger features';

  @override
  String get subFeatLedger => 'Ledger · asset management';

  @override
  String get subFeatBudget => 'Budget · savings goals · calendar';

  @override
  String get subFeatSecurities =>
      'Securities link · real-time quotes · real-time asset value';

  @override
  String get subStarted => 'Your Pro subscription has started.';

  @override
  String get subFailed => 'Couldn\'t start the subscription.';

  @override
  String get subCancelConfirmTitle => 'Cancel Pro plan';

  @override
  String subCancelConfirmMsg(String date) {
    return 'If you cancel, you will switch to the Free plan from $date and the Stocks tab will lock. You can keep using Pro features until then.';
  }

  @override
  String get subCancel => 'Cancel subscription';

  @override
  String get subKeep => 'Keep';

  @override
  String get subCanceled => 'Canceled the subscription.';

  @override
  String get subCancelFailed => 'Couldn\'t cancel the subscription.';

  @override
  String get subNextBillingDate => 'Next billing date';

  @override
  String get subStartPro => 'Start Pro';

  @override
  String get subStartProSoon => 'Opening soon';

  @override
  String get subLoadFailed => 'Couldn\'t load your subscription';

  @override
  String get subLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get secLoadFailed => 'Couldn\'t load your securities info';

  @override
  String subPricePerMonth(String amount) {
    return '$amount / mo';
  }

  @override
  String subPricePerYear(String amount) {
    return '$amount / yr';
  }

  @override
  String subNextBillingNoAmount(String date) {
    return 'Next billing $date';
  }

  @override
  String get subConnected => 'Connected';

  @override
  String subBrokerStatusConnectedAt(String date) {
    return 'Connected · Checked $date';
  }

  @override
  String get subBrokerStatusNone => 'Not connected';

  @override
  String subBrokerDisconnectConfirmTitle(String broker) {
    return 'Disconnect $broker?';
  }

  @override
  String get subBrokerDisconnectConfirmBody =>
      'This broker\'s holdings and prices will no longer be imported. To connect again, you\'ll need to enter the keys again.';

  @override
  String get subConnect => 'Connect';

  @override
  String get subBrokerInvalidCred => 'The credentials are not valid.';

  @override
  String get subBrokerConnectFailed => 'Couldn\'t connect to the broker.';

  @override
  String get subDisconnectFailed => 'Couldn\'t disconnect.';

  @override
  String get memoNew => 'Add memo';

  @override
  String get memoEditTitle => 'Edit memo';

  @override
  String get memoLoadError => 'Couldn\'t load memos';

  @override
  String memoSectionPinned(int count) {
    return 'Pinned · $count';
  }

  @override
  String memoSectionAll(int count) {
    return 'All memos · $count';
  }

  @override
  String get memoEmptyDesc =>
      'Tap the + button at the bottom right to write your first memo.';

  @override
  String get memoSearchEmptyDesc => 'Try a different search term.';

  @override
  String get memoUntitled => 'Untitled';

  @override
  String get memoDeleteTitle => 'Delete memo';

  @override
  String memoDeleteConfirm(String name) {
    return 'Delete the \"$name\" memo? This can\'t be undone.';
  }

  @override
  String get memoFieldTitle => 'Title';

  @override
  String get memoTitleRequired => 'Please enter a title.';

  @override
  String get memoFieldContent => 'Content';

  @override
  String get memoContentPlaceholder => 'Write your memo here';

  @override
  String get memoFieldTag => 'Tag';

  @override
  String get memoTagNone => 'No tag';

  @override
  String get memoTagEmptyHint => 'Create tags in Settings › Memo tags.';

  @override
  String get memoAllChip => 'All';

  @override
  String get memoLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get memoTagFilter => 'Filter by tag';

  @override
  String get memoSaved => 'Saved.';

  @override
  String get memoSaveFailed => 'Couldn\'t save. Please try again in a moment.';

  @override
  String get memoSaveFailedToast => 'Couldn\'t save the memo.';

  @override
  String get memoDeleteFailed => 'Couldn\'t delete the memo.';

  @override
  String get memoPinFailed =>
      'Couldn\'t change the pin. Please try again in a moment.';

  @override
  String memoModifiedAt(String time) {
    return 'Edited $time';
  }

  @override
  String memoMoreOf(String name) {
    return 'More for $name';
  }

  @override
  String get memoSwipeUnpin => 'Unpin';

  @override
  String get mtagSaveFailed => 'Couldn\'t save. Please try again in a moment.';

  @override
  String get mtagDeleteFailed => 'Couldn\'t delete the tag.';

  @override
  String get mtagDeleteFailedNoRetry =>
      'Couldn\'t delete the tag. Please try again in a moment.';

  @override
  String get ttagSaveFailed => 'Couldn\'t save. Please try again in a moment.';

  @override
  String get ttagDeleteFailed => 'Couldn\'t delete the tag.';

  @override
  String get ttagDeleteFailedNoRetry =>
      'Couldn\'t delete the tag. Please try again in a moment.';

  @override
  String get memoNewTag => 'Add tag';

  @override
  String get memoTagNamePlaceholder => 'e.g. Ideas';

  @override
  String get memoDeleteTagTitle => 'Delete tag';

  @override
  String memoDeleteTagConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count memos',
      one: '1 memo',
    );
    return 'Deleting \"$name\" will leave $_temp0 using it untagged. This can\'t be undone.';
  }

  @override
  String get memoTagLoadError => 'Couldn\'t load tags';

  @override
  String get mtagTitle => 'Memo tags';

  @override
  String get mtagDesc =>
      'Tags you attach to memos. They are used to filter the Memos screen. If you delete a tag, its memos stay as \'No tag\'.';

  @override
  String get mtagEmpty => 'No tags yet';

  @override
  String get mtagEditTitle => 'Edit tag';

  @override
  String mtagUsage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count memos',
      one: '1 memo',
    );
    return 'Used by $_temp0';
  }

  @override
  String get memoPinToTop => 'Pin to top';

  @override
  String get memoFieldColor => 'Color';

  @override
  String get dateToday => 'Today';

  @override
  String get dateTomorrow => 'Tomorrow';

  @override
  String get dateYesterday => 'Yesterday';

  @override
  String dateDaysAgo(int n) {
    return '$n days ago';
  }

  @override
  String get dateJustNow => 'Just now';

  @override
  String dateMinutesAgo(int n) {
    return '$n min ago';
  }

  @override
  String dateHoursAgo(int n) {
    return '$n hr ago';
  }

  @override
  String get todoNoDue => 'No due date';

  @override
  String dayN(int d) {
    return 'Day $d';
  }

  @override
  String get constHeroTodayTarget => 'Today\'s constellation';

  @override
  String constHeroCollectedBang(String name) {
    return '$name collected!';
  }

  @override
  String constHeroStarlightCount(int lit, int goal) {
    return '$lit/$goal starlight';
  }

  @override
  String get constHeroCaptionDone =>
      'Etched in your collection · shines brighter as you complete more';

  @override
  String constHeroCaptionProgress(int count) {
    return '$count done today';
  }

  @override
  String constHeroCaptionMemo(int count) {
    return 'Memo starlight +$count';
  }

  @override
  String constHeroCaptionRemain(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stars to go',
      one: '1 star to go',
    );
    return '$_temp0';
  }

  @override
  String get constHeroCaptionEmpty => 'Complete to-dos to light up the stars';

  @override
  String constHeroStreak(int count) {
    return '$count-day streak';
  }

  @override
  String constHeroGuardInfo(int count) {
    return 'Guard $count · High +3 · Medium +2 · Low +1';
  }

  @override
  String get constMySkyTitle => 'My night sky';

  @override
  String constMySkyTotal(int count) {
    return '$count collected';
  }

  @override
  String get constMySkySubtitle => 'Last 2 weeks · cloudy nights count too';

  @override
  String get constCollectionTitle => 'Constellation collection';

  @override
  String constCollectionProgress(int collected, int total) {
    return '$collected/$total collected';
  }

  @override
  String get constCollectionSubtitle =>
      'Gather starlight equal to the stars to collect';

  @override
  String get constCollectionTodayBadge => 'Today\'s goal';

  @override
  String constCollectionTimes(int count) {
    return '$count×';
  }

  @override
  String get constCollectionNotCollected => 'Not yet';

  @override
  String get constDetailNotMet => 'A constellation you haven\'t met yet';

  @override
  String get todoDetailTitle => 'To-do details';

  @override
  String get todoDetailStatus => 'Status';

  @override
  String get todoStatusPending => 'Pending';

  @override
  String get todoDetailCompletedAt => 'Completed at';

  @override
  String get memoDetailNoContent => 'No content';

  @override
  String get calEventDetailTitle => 'Event details';

  @override
  String get exportTab => 'Export';

  @override
  String get importTab => 'Import';

  @override
  String get importSourceTitle => 'Which app are you importing from?';

  @override
  String get importSourceGroo => '그루 담다';

  @override
  String get importSourceGrooDesc => 'File exported from 그루 담다';

  @override
  String get importSourceEasybudget => 'EasyBudget · Money Manager';

  @override
  String get importSourceEasybudgetDesc => 'Excel backup';

  @override
  String get importSourceBanksalad => 'Banksalad';

  @override
  String get importSourceBanksaladDesc => 'Ledger export';

  @override
  String get importSourceToss => 'Toss';

  @override
  String get importSourceTossDesc => 'Transactions';

  @override
  String get importSourceCustom => 'Custom';

  @override
  String get importSourceCustomDesc => 'Map CSV/Excel yourself';

  @override
  String get importUploadTitle => 'Upload file';

  @override
  String get importUploadDesc =>
      'Upload a CSV or Excel (.xlsx, .xls) file. Up to 10 MB.';

  @override
  String get importNotice =>
      'Imported data is added to existing transactions without overwriting. Check duplicates and errors in the preview.';

  @override
  String get importFileTitle => 'File to import';

  @override
  String importRowsDetected(int total, int valid) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat validNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String validString = validNumberFormat.format(valid);

    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$totalString rows',
      one: '1 row',
    );
    return '$_temp0 · $validString valid';
  }

  @override
  String get importChange => 'Change';

  @override
  String get importMapTitle => 'Column mapping';

  @override
  String get importMapDesc =>
      'Connect file columns to ledger fields. Review auto-detected values and adjust.';

  @override
  String get importNotMapped => '— Don\'t import —';

  @override
  String get importFieldSubcategory => 'Subcategory';

  @override
  String get importFieldTime => 'Time';

  @override
  String get importFieldMerchant => 'Merchant';

  @override
  String get importFieldPaymentMethod => 'Payment method';

  @override
  String importBlockedTitle(String names) {
    return 'Cannot create subcategories under $names — it already has transactions';
  }

  @override
  String get importBlockedDesc =>
      'Rows using it will fail. Move its transactions into a subcategory or change the category in the file.';

  @override
  String get categoryMoveTxAction => 'Move';

  @override
  String get categoryMoveTxTitle => 'Move transactions';

  @override
  String get categoryMoveTxEntry => 'Move transactions';

  @override
  String categoryMoveTxDesc(String name) {
    return 'Moves all transactions, recurring transactions and split transactions from $name.';
  }

  @override
  String get categoryMoveTxModeNew => 'Create subcategory';

  @override
  String get categoryMoveTxModeExisting => 'Move to existing';

  @override
  String get categoryMoveTxMode => 'How to move';

  @override
  String get categoryMoveTxChildName => 'New subcategory name';

  @override
  String get categoryMoveTxChildPlaceholder => 'e.g. Lectures';

  @override
  String categoryMoveTxNewHint(String name) {
    return 'Creates it under $name and moves all transactions there, so you can add more subcategories.';
  }

  @override
  String get categoryMoveTxTarget => 'Target category';

  @override
  String get categoryMoveTxTargetPlaceholder => 'Choose a category';

  @override
  String get categoryMoveTxHint =>
      'Only bottom-level categories of the same type can be chosen.';

  @override
  String get categoryMoveTxNoTarget =>
      'No category to move to. Please create one first.';

  @override
  String get categoryMoveTxErrChildName =>
      'Please enter a name for the new subcategory.';

  @override
  String get categoryMoveTxErrTarget => 'Please choose a category to move to.';

  @override
  String categoryMoveTxDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Moved $count items.',
      one: 'Moved 1 item.',
    );
    return '$_temp0';
  }

  @override
  String get importFieldDate => 'Date';

  @override
  String get importFieldType => 'Income/Expense';

  @override
  String get importFieldAmount => 'Amount';

  @override
  String get importFieldCategory => 'Category';

  @override
  String get importFieldAsset => 'Asset/Method';

  @override
  String get importFieldMemo => 'Memo';

  @override
  String importPreviewDesc(int dup) {
    final intl.NumberFormat dupNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String dupString = dupNumberFormat.format(dup);

    String _temp0 = intl.Intl.pluralLogic(
      dup,
      locale: localeName,
      other: '$dupString possible duplicates',
      one: '1 possible duplicate',
    );
    return '$_temp0';
  }

  @override
  String get importIncome => 'Income';

  @override
  String get importExpense => 'Expense';

  @override
  String get importOptionsTitle => 'Import options';

  @override
  String get importOptDupSkip => 'Skip duplicate transactions';

  @override
  String importOptDupSkipDesc(int dup) {
    final intl.NumberFormat dupNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String dupString = dupNumberFormat.format(dup);

    String _temp0 = intl.Intl.pluralLogic(
      dup,
      locale: localeName,
      other: '$dupString rows',
      one: '1 row',
    );
    return 'Excludes $_temp0 with the same date, amount, and content.';
  }

  @override
  String get importOptAutoCat => 'Auto-create new categories';

  @override
  String get importOptAutoCatDesc =>
      'Missing categories are created automatically.';

  @override
  String get importPrev => 'Back';

  @override
  String importDoImport(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Import $countString';
  }

  @override
  String importDoneCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString transactions',
      one: '1 transaction',
    );
    return 'Imported $_temp0';
  }

  @override
  String importDoneDetail(int skipped, int failed) {
    final intl.NumberFormat skippedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String skippedString = skippedNumberFormat.format(skipped);
    final intl.NumberFormat failedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String failedString = failedNumberFormat.format(failed);

    return '$skippedString skipped · $failedString not imported.';
  }

  @override
  String get importAnother => 'Import another file';

  @override
  String get importStepUpload => 'Choose file';

  @override
  String get importStepMapping => 'Map columns';

  @override
  String get exportTabsLabel => 'Export and import data';

  @override
  String get exportSelectAll => 'All';

  @override
  String get exportCountsFailed => 'Couldn\'t load the counts.';

  @override
  String get exportPreviewFailed => 'Couldn\'t load the preview.';

  @override
  String get exportRangePlaceholder => 'Select a range';

  @override
  String get exportStalled => 'The download stopped.';

  @override
  String get exportFailed => 'Couldn\'t export.';

  @override
  String get exportPreviewTabsLabel => 'Preview data type';

  @override
  String importStepMeta(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get importBusy => 'Importing';

  @override
  String get withdrawPasswordPlaceholder => 'Enter your current password';

  @override
  String get withdrawLocked =>
      'You got it wrong 5 times. Please request a new code.';

  @override
  String get importStepUploadDesc => 'Choose the app and the file to import.';

  @override
  String get importStepMappingDesc =>
      'Check the columns and review the transactions before importing.';

  @override
  String get withdrawCodeHint =>
      'If you do not see it, check your spam folder.';

  @override
  String get withdrawPasswordWrong =>
      'The password is wrong. Please check it again.';

  @override
  String get withdrawLoadFailedDescription => 'Please try again in a moment.';

  @override
  String exportPreviewFooter(int rows, int types, int total) {
    final intl.NumberFormat rowsNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String rowsString = rowsNumberFormat.format(rows);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other: '$rowsString rows',
      one: '$rowsString row',
    );
    String _temp1 = intl.Intl.pluralLogic(
      types,
      locale: localeName,
      other: '$types selected types',
      one: '$types selected type',
    );
    return 'Top $_temp0 · $_temp1, about $totalString in total';
  }

  @override
  String get exportColumnRefunded => 'Refunded';

  @override
  String get exportColumnIncludedInTotal => 'Include in total assets';

  @override
  String get exportColumnAmountHidden => 'Amount hidden';

  @override
  String get exportColumnPinned => 'Pinned';

  @override
  String get exportColumnAllDay => 'All day';

  @override
  String get exportColumnSortOrder => 'Sort order';

  @override
  String get exportColumnCreatedAt => 'Created at';

  @override
  String get exportColumnStart => 'Start';

  @override
  String get exportColumnEnd => 'End';

  @override
  String get exportColumnDueDate => 'Due date';

  @override
  String get exportColumnCompletedAt => 'Completed at';

  @override
  String get exportPreviewEmptyTitle => 'Nothing to preview';

  @override
  String importCreatedCatTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString categories created',
      one: '1 category created',
    );
    return '$_temp0';
  }

  @override
  String importNewCatMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '+$countString more';
  }

  @override
  String importFailuresTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString failed rows',
      one: '1 failed row',
    );
    return '$_temp0';
  }

  @override
  String importFailureLine(int line) {
    return 'Line $line';
  }

  @override
  String importFailuresCapped(int total, int shown) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);

    return 'Showing the first $shownString of $totalString failures.';
  }

  @override
  String get importFailReasonDate => 'Couldn\'t read the date';

  @override
  String get importFailReasonAmount => 'Couldn\'t read the amount';

  @override
  String get importFailReasonType => 'Couldn\'t tell income from expense';

  @override
  String get importFailReasonParentHasTx =>
      'This category has its own transactions so no subcategory can be created';

  @override
  String get importFailReasonResolve => 'Couldn\'t match the category or asset';

  @override
  String get importFailReasonSave => 'Something went wrong while saving';

  @override
  String get importFailReasonUnknown => 'Failed for an unknown reason';

  @override
  String get importFileTooLarge => 'Files up to 10 MB can be uploaded.';

  @override
  String get importFileInvalid => 'Only CSV or Excel files can be uploaded.';

  @override
  String get importAnalyzeFailed => 'Couldn\'t read the file.';

  @override
  String get importBadgeError => 'Error';

  @override
  String get importBadgeDup => 'Duplicate';

  @override
  String get importBadgeTransferSkip => 'Transfer skipped';

  @override
  String get importGoExpense => 'Go to Ledger';

  @override
  String get calDetailDday => 'D-DAY';

  @override
  String calDetailDdayLeft(int n) {
    return 'D-$n';
  }

  @override
  String calDetailDdayPast(int n) {
    return '${n}d ago';
  }

  @override
  String calDetailDurationH(int h) {
    return '$h hr';
  }

  @override
  String calDetailDurationHM(int h, int m) {
    return '$h hr $m min';
  }

  @override
  String calDetailDurationM(int m) {
    return '$m min';
  }

  @override
  String get categoryReorderEdit => 'Reorder';

  @override
  String get categoryReorderHint =>
      'Drag the handle to reorder. Parents move among parents; subcategories move within their parent.';

  @override
  String get txmSpendSummary => 'Spending summary';

  @override
  String get txmInsightLessPre => 'Spending ';

  @override
  String txmInsightLessHl(String amount) {
    return '$amount less';
  }

  @override
  String get txmInsightLessPost => ' than last month';

  @override
  String get txmInsightMorePre => 'Spending ';

  @override
  String txmInsightMoreHl(String amount) {
    return '$amount more';
  }

  @override
  String get txmInsightMorePost => ' than last month';

  @override
  String get txmInsightSame => 'Spending about the same as last month';

  @override
  String get txmInsightNone => 'No transactions this month';

  @override
  String get txmInsightTopCatPre => 'Spent the most on ';

  @override
  String get txmInsightTopCatPost => ' this month';

  @override
  String txmPrevMonthBtn(String month) {
    return 'View $month history';
  }

  @override
  String txmEmptyMonth(String month) {
    return 'No transactions in $month';
  }

  @override
  String get txmEmptyMonthDesc =>
      'Browse another month or add your first transaction.';

  @override
  String get txmToday => 'Today';

  @override
  String get txmYesterday => 'Yesterday';

  @override
  String tdmTodayLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to-dos today',
      one: '1 to-do today',
    );
    return '$_temp0';
  }

  @override
  String get tdmTodayDone => 'All done for today!';

  @override
  String get tdmTodayNone => 'No to-dos today';

  @override
  String get tdmNightSkyBtn => 'Night sky';

  @override
  String tdmStarlightHint(int lit, int goal, int left, String name) {
    return 'Starlight $lit/$goal · $left more to collect $name';
  }

  @override
  String tdmCollectedHint(String name, int streak) {
    return '$name collected · $streak-day streak';
  }

  @override
  String tdmDoneRatio(int done, int total) {
    return '$done/$total done';
  }

  @override
  String get tdmFilterTag => 'Tags';

  @override
  String get tdmHideDone => 'Hide completed';

  @override
  String tdmEmptyMonth(String month) {
    return 'No to-dos in $month';
  }

  @override
  String get tdmEmptyMonthDesc => 'Add one with the + button below.';

  @override
  String get tdmEmptyFilter => 'No to-dos match the filters';

  @override
  String get tdmEmptyFilterDesc => 'Change or clear the conditions.';

  @override
  String tdmStarToastGain(int gain, int left) {
    return 'Got $gain starlight, $left more to collect the constellation.';
  }

  @override
  String tdmStarToastCollected(int gain) {
    return 'Got $gain starlight and collected today\'s constellation.';
  }

  @override
  String constHeroLabel(String name, int lit, int goal) {
    return 'Today\'s constellation $name $lit/$goal starlight';
  }

  @override
  String get constFailToday => 'Couldn\'t load the night sky';

  @override
  String get constFailSky => 'Couldn\'t load your night sky';

  @override
  String get constFailCollection =>
      'Couldn\'t load the constellation collection';

  @override
  String get constLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get frpLoadFailed => 'Couldn\'t load the observation report';

  @override
  String frpRowName(String name) {
    return 'Observation report, today\'s constellation $name';
  }

  @override
  String constMySkyCellToday(String date) {
    return '$date, today';
  }

  @override
  String constMySkyCellCollected(String date, String name) {
    return '$date, collected $name';
  }

  @override
  String constMySkyCellCloudy(String date) {
    return '$date, cloudy night';
  }

  @override
  String constMySkyCellRest(String date) {
    return '$date, rest night';
  }

  @override
  String get constCollectionBadgeNew => 'NEW';

  @override
  String constCollectionViewOwnedNamed(String name) {
    return 'View $name';
  }

  @override
  String constCollectionViewLockedNamed(String name) {
    return 'Preview $name';
  }

  @override
  String constDetailSkyName(String name) {
    return 'Constellation $name drawing';
  }

  @override
  String get constDetailStarCountLabel => 'Stars';

  @override
  String constDetailStarCountValue(int count) {
    return '$count';
  }

  @override
  String get constDetailCollectLabel => 'Collected';

  @override
  String constDetailCollectValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return '$_temp0';
  }

  @override
  String get frpPrevWeek => 'Previous week';

  @override
  String get frpNextWeek => 'Next week';

  @override
  String get frpObsWitheredGuard => 'Cloudy night · streak kept by cloud guard';

  @override
  String frpPctBang(String pct) {
    return '$pct achieved!';
  }

  @override
  String frpMissedWeight(int count) {
    return 'Starlight +$count';
  }

  @override
  String get frpLegendMemo => 'Memo starlight';

  @override
  String get frpBarsName => 'Starlight by weekday';

  @override
  String frpStampName(int count) {
    return 'Day $count of your streak';
  }

  @override
  String get constDetailTodayDesc => 'Today\'s constellation';

  @override
  String get constDetailTodayProgress => 'Starlight gathered today';

  @override
  String constDetailTodayPct(String pct) {
    return '$pct';
  }

  @override
  String constDetailTodayRemain(int lit, int goal, int count) {
    return '$lit/$goal starlight · $count to go';
  }

  @override
  String constDetailTodayAll(int lit, int goal) {
    return '$lit/$goal starlight';
  }

  @override
  String get nightSkyTitle => 'Night sky';

  @override
  String get forestReportTitle => 'Observation report';

  @override
  String get fcolViewCta => 'View';

  @override
  String get fcolPreviewCta => 'Preview';

  @override
  String fcolLockedHint(int count) {
    return 'Gather $count starlight in one night to meet it.';
  }

  @override
  String get frpObsResult => 'Observation result';

  @override
  String frpObsToday(String name, int lit, int goal) {
    return '$name $lit/$goal in progress';
  }

  @override
  String frpObsCollected(String name) {
    return '$name collected!';
  }

  @override
  String get frpObsWithered => 'Cloudy night';

  @override
  String get frpObsRest => 'A restful night';

  @override
  String frpStampDays(int count) {
    return 'Day $count';
  }

  @override
  String get frpStampLabel => 'streak!';

  @override
  String get frpStarGather => 'Starlight gathering';

  @override
  String frpPctBadge(String pct) {
    return '$pct achieved';
  }

  @override
  String get frpTileStar => 'Starlight gathered';

  @override
  String frpTileStarVal(int count) {
    return '$count';
  }

  @override
  String get frpTileDone => 'To-dos completed';

  @override
  String frpTileDoneVal(int count) {
    return '$count';
  }

  @override
  String get frpAnalysis => 'Starlight analysis';

  @override
  String frpLegendItem(String label, int count) {
    return '$label done $count';
  }

  @override
  String get frpMissed => 'Stars left unlit';

  @override
  String get frpMissedAllDone =>
      'You lit every star tonight. The rest waits for tomorrow!';

  @override
  String get frpMissedNoneLeft => 'No to-dos left.';

  @override
  String frpMissedCount(int count) {
    return '$count';
  }

  @override
  String frpAsOf(String ts) {
    return 'as of $ts';
  }

  @override
  String get settingsMenuTodoTag => 'To-do tags';

  @override
  String get settingsMenuMemoTag => 'Memo tags';

  @override
  String ttagUsage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count to-dos',
      one: '1 to-do',
    );
    return 'Used by $_temp0';
  }

  @override
  String calLabelUsage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
    );
    return 'Used by $_temp0';
  }

  @override
  String get ttagEditTitle => 'Edit tag';

  @override
  String get ttagTitle => 'To-do tags';

  @override
  String get ttagDesc =>
      'Tags you attach to to-dos. They are used for filtering and counts on the To-dos screen. If you delete a tag, its to-dos stay as \'No tag\'.';

  @override
  String get ttagAddCta => 'Add tag';

  @override
  String get ttagColorLabel => 'Color';

  @override
  String get ttagNameLabel => 'Name';

  @override
  String get ttagEmpty => 'No tags yet';

  @override
  String get smsPasteTitle => 'Payment text capture';

  @override
  String get smsPasteDesc =>
      'Paste a card payment text and we will read the amount, merchant and time to fill in the expense form. You can review it before saving.';

  @override
  String get smsPasteFieldLabel => 'Payment text';

  @override
  String get smsPastePlaceholder => '[Web발신]\n숲빛카드 5,500원\n골목찻집';

  @override
  String get smsPasteAction => 'Read text';

  @override
  String get smsPasteFromClipboard => 'Paste from clipboard';

  @override
  String get smsClipboardEmpty => 'No text in the clipboard.';

  @override
  String get smsParseFailed =>
      'We couldn\'t read the text. Please try again in a moment.';

  @override
  String get smsNotRecognized =>
      'This doesn\'t look like a payment text. Please check that the whole message was pasted.';

  @override
  String get smsCancelNotice =>
      'This is a cancellation text. Automatic recording is not supported — find the original expense and record it as a refund.';

  @override
  String get smsLowConfidence =>
      'Some fields couldn\'t be read. Please review and fill them in.';

  @override
  String get smsRememberCard =>
      'Remember this card and link it automatically next time';

  @override
  String get moreItemSmsPaste => 'Payment text capture';

  @override
  String get moreDescSmsPaste => 'Paste a card payment text to add an expense';

  @override
  String get smsClipboardBannerTitle => 'Record an expense from copied text?';

  @override
  String get smsClipboardBannerDesc =>
      'If it\'s a payment text, paste it to record it.';

  @override
  String get smsInboxTitle => 'Payment inbox';

  @override
  String get smsInboxClear => 'Clear';

  @override
  String get smsInboxEmpty => 'No payment notifications yet';

  @override
  String get smsInboxEmptyDesc =>
      'Detected card payments collect here. Tap one to record it as an expense.';

  @override
  String get smsInboxRemoveTitle => 'Delete this message?';

  @override
  String smsInboxRemoveConfirm(String target) {
    return '$target will be removed from the list. It won\'t be recorded.';
  }

  @override
  String smsInboxRemoveLabel(String name) {
    return 'Delete $name';
  }

  @override
  String get smsInboxClearTitle => 'Delete all messages?';

  @override
  String smsInboxClearConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'All $count messages in the inbox will be removed. They won\'t be recorded.',
      one: 'The 1 message in the inbox will be removed. It won\'t be recorded.',
    );
    return '$_temp0';
  }

  @override
  String get smsPermissionOffTitle =>
      'We can\'t notify you about detected payments';

  @override
  String get smsPermissionOffDesc =>
      'Turn on the notification permission and we will tell you as soon as a payment is detected. Detection keeps working either way and results collect in the inbox.';

  @override
  String get moreItemSmsInbox => 'Payment inbox';

  @override
  String get moreDescSmsInbox => 'Record detected card payments as expenses';

  @override
  String get smsNotiAccessOffTitle => 'Payment detection is off';

  @override
  String get smsNotiAccessOffDesc =>
      'Turn on notification access to read payment notifications from card and bank apps as well as payment texts. Only payment notifications are read — everything else is discarded immediately.';

  @override
  String get updateAutoBlockerTitle =>
      'Turn off Samsung Auto Blocker to install';

  @override
  String get updateAutoBlockerDesc =>
      'Galaxy devices block installing apps from outside the store by default. It is not that this app is unsafe — the feature blocks the install path itself, so the download will not install while it is on.';

  @override
  String get updateAutoBlockerPath =>
      'Turn it off in Settings > Security and privacy > Auto Blocker. You can turn it back on after installing.';

  @override
  String get updateAutoBlockerAfterDirect =>
      'Turn off Auto Blocker, come back, and tap download. You can turn it back on after installing.';

  @override
  String get updateAutoBlockerAfterSecurity =>
      'Find Auto Blocker in the list and turn it off. You can turn it back on after installing.';

  @override
  String get updateAutoBlockerOpen => 'Open settings';

  @override
  String get settingsSecuritiesLink => 'Securities links';

  @override
  String get settingsSecuritiesLinkDesc =>
      'Register your own API key to auto-import holdings and prices. Keys are stored encrypted on the server and used only by you.';

  @override
  String get securitiesLoadError => 'Couldn\'t load the securities list';

  @override
  String get subBrokerSectionTitle => 'Securities data';

  @override
  String get subBrokerPrimary => 'Primary';

  @override
  String get subBrokerUseAsPrimary => 'Use as primary';

  @override
  String get subBrokerPrimaryNotice =>
      'Your assets are valued using the provider selected here.';

  @override
  String get subBrokerPrimaryFailed => 'Couldn\'t change the primary broker.';

  @override
  String subBrokerConnected(String broker) {
    return '$broker is connected.';
  }

  @override
  String get subBrokerDisconnected => 'Disconnected.';

  @override
  String subBrokerPrimaryChanged(String broker) {
    return 'Assets are now valued with $broker.';
  }

  @override
  String subBrokerKeyNotice(String broker) {
    return 'Your key is stored encrypted on the server and used only by you. Get yours from the $broker developer center.';
  }

  @override
  String subBrokerToggleReveal(String field) {
    return 'Show $field';
  }

  @override
  String get brokerToss => 'Toss Securities';

  @override
  String get brokerNamu => 'NAMUH Securities';

  @override
  String get stocksBrokerUnsupported =>
      'This app doesn\'t know that provider yet. Update the app to see it.';

  @override
  String get namuPriceEmpty => 'No current price for this instrument';

  @override
  String get namuTabDomestic => 'Domestic';

  @override
  String get namuTabOverseas => 'Overseas';

  @override
  String get expFilterMatch => 'Condition matching';

  @override
  String get expFilterMatchAll => 'Match all';

  @override
  String get expFilterMatchAny => 'Match any';

  @override
  String get expFilterMatchHint =>
      'You can choose this once two or more conditions are set.';

  @override
  String get expFilterAddPeriod => 'Add period';

  @override
  String get expFilterAddAmountRange => 'Add range';

  @override
  String get expFilterPeriodAlwaysAnd =>
      'Periods always apply on top of the other conditions.';

  @override
  String get expFilterRemoveRow => 'Remove this row';

  @override
  String expFilterExcluded(int count) {
    return '$count excluded';
  }

  @override
  String get expRecordOnlyBadge => 'Record only';

  @override
  String get expRecordOnlyNote =>
      'This was added to a cycle that was already paid, so it is kept as a record only. It was not taken from your account.';

  @override
  String expRecordOnlyPartNote(String amount) {
    return '$amount of this belongs to cycles that were already paid, so it is kept as a record only. The remaining installments are billed as usual.';
  }

  @override
  String get expClosedCycleLine =>
      'This cycle has already been paid. Only the record changes, and your account balance stays the same.';

  @override
  String get expClosedCycleToast =>
      'This cycle is already paid, so only the record changes and your balance stays the same.';

  @override
  String get expClosedCyclePartLine =>
      'Installments from past cycles stay as records only.';

  @override
  String get expFixBalance => 'Fix balance';

  @override
  String get expMoneyLockedNote =>
      'This transaction has already been paid. To change the amount or date, tap Rewrite';

  @override
  String get expMoneyLockedPaidOffNote =>
      'This transaction has already been paid. It is a paid-off installment, so the amount and date can\'t be changed.';

  @override
  String get expRewrite => 'Rewrite';

  @override
  String get expRewriteConfirmLead =>
      'The original transaction is deleted and replaced with a new one.';

  @override
  String get expRewriteConfirmClosed =>
      'Only the record changes, and your account balance stays the same.';

  @override
  String expRewriteConfirmOpen(String date) {
    return 'The new transaction is billed on the $date payment. The original is removed from the paid cycle as a record only.';
  }

  @override
  String get expSaveConfirmTitle => 'Save this?';

  @override
  String get assetPreRegistrationNote =>
      'These transactions are from before the card was added, so they may not match your actual statement';

  @override
  String get assetRecordCycle => 'Record-only cycle';

  @override
  String assetClosedPaidLine(String paid, String diff) {
    return '$paid left your account. The other $diff is kept as a record only';
  }

  @override
  String assetClosedOverpaidLine(String recorded, String paid) {
    return 'The record shows $recorded, but $paid left your account';
  }

  @override
  String get assetSetPaymentDay => 'Set payment day';

  @override
  String get dsProgressCircleLabel => 'Loading';

  @override
  String get dsLoadingWaiting => 'Loading…';

  @override
  String get dsLoadingSlow => 'This is taking longer than usual.';

  @override
  String dsProgressOver(String amount) {
    return '$amount over';
  }

  @override
  String get dsProgressReached => 'Reached';

  @override
  String dsProgressSemantics(String label, String max, String current) {
    return '$label: $current of $max';
  }

  @override
  String get dsFieldOptional => 'Optional';

  @override
  String dsFieldCountSemantics(int count, int max) {
    return '$count of $max characters';
  }

  @override
  String get dsInputClear => 'Clear';

  @override
  String get dsInputSignNegative => 'Negative';

  @override
  String get fixedSwitchExpense => 'Fixed expense';

  @override
  String get fixedSwitchIncome => 'Fixed income';

  @override
  String get fixedHintExpense =>
      'Money that goes out every month like rent or phone bills. You can view it separately in statistics.';

  @override
  String get fixedHintIncome =>
      'Money that comes in every month like a salary. You can view it separately in statistics.';

  @override
  String get fixedBadge => 'Fixed';

  @override
  String get recurringFixedSub =>
      'Transactions this schedule creates from now on are recorded as fixed';

  @override
  String get presetFixedTitleExpense => 'Record as fixed expense';

  @override
  String get presetFixedTitleIncome => 'Record as fixed income';

  @override
  String get presetFixedDesc =>
      'Transactions made from this preset count as fixed in statistics.';

  @override
  String get hideCardStatsFixed => 'Fixed vs. variable tab';

  @override
  String get statsTabFixed => 'Fixed vs. variable';

  @override
  String get statsFixedViewAria => 'View';

  @override
  String get statsFixedViewAll => 'All';

  @override
  String get statsFixedViewVariable => 'Excl. fixed';

  @override
  String get statsFixedViewFixed => 'Fixed only';

  @override
  String get statsDonutCenterVariable => 'Excl. fixed';

  @override
  String get statsDonutCenterFixed => 'Fixed';

  @override
  String get statsFixedExpenseTitle => 'Spending: fixed vs. variable';

  @override
  String get statsFixedIncomeTitle => 'Income: fixed vs. variable';

  @override
  String get statsFixedExpenseNone => 'No spending in this period';

  @override
  String get statsFixedIncomeNone => 'No income in this period';

  @override
  String get statsFixedTotalExpense => 'Total spending';

  @override
  String get statsFixedTotalIncome => 'Total income';

  @override
  String get statsFixedFixedExpense => 'Fixed spending';

  @override
  String get statsFixedFixedIncome => 'Fixed income';

  @override
  String get statsFixedVariableExpense => 'Spending excl. fixed';

  @override
  String get statsFixedVariableIncome => 'Income excl. fixed';

  @override
  String statsFixedBarSemantics(String kind, String fixed, String variable) {
    return '$fixed fixed, $variable variable of $kind';
  }

  @override
  String statsFixedInsightExpense(String pct, String josa) {
    return '$pct of spending is fixed. Spending excluding fixed is';
  }

  @override
  String statsFixedInsightIncome(String pct, String josa) {
    return '$pct of income is fixed. Income excluding fixed is';
  }

  @override
  String get statsFixedInsightTail => '.';

  @override
  String get statsFixedEmptyDesc =>
      'Mark monthly items like rent or salary as fixed to see them separately here';

  @override
  String get statsFixedManage => 'Fixed item cleanup';

  @override
  String get statsFixedManageHint =>
      'Items with the same name every month can be set in one go';

  @override
  String get statsFixedTrendTitle => 'Monthly fixed vs. variable';

  @override
  String get statsFixedTrendKindAria => 'Spending or income';

  @override
  String get statsFixedTrendRecent => 'Last 6 months';

  @override
  String get statsFixedKindExpense => 'Spending';

  @override
  String get statsFixedKindIncome => 'Income';

  @override
  String get statsFixedLegendFixed => 'Fixed';

  @override
  String get statsFixedLegendVariable => 'Variable';

  @override
  String get statsFixedCategoryTitle => 'Fixed vs. variable by category';

  @override
  String statsFixedCategoryFixedPart(String pct) {
    return 'Fixed $pct';
  }

  @override
  String get statsFixedBulkTitle => 'Fixed item cleanup';

  @override
  String statsFixedBulkDesc(String range) {
    return 'Transactions in $range. Items with the same name are grouped. Balances don\'t change, only how statistics classify them.';
  }

  @override
  String get statsFixedBulkUntitled => 'Untitled';

  @override
  String get statsFixedBulkTargetAria => 'Change to';

  @override
  String get statsFixedBulkToFixed => 'Mark as fixed';

  @override
  String get statsFixedBulkToVariable => 'Back to variable';

  @override
  String statsFixedBulkGroupSub(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get statsFixedBulkBadgeAll => 'Fixed';

  @override
  String statsFixedBulkBadgeSome(int fixed, int count) {
    return 'Fixed $fixed/$count';
  }

  @override
  String get statsFixedBulkEmpty =>
      'No transactions to organize in this period';

  @override
  String statsFixedBulkApply(int count) {
    return 'Apply to $count';
  }

  @override
  String statsFixedBulkDoneFixed(int count) {
    return 'Marked $count as fixed.';
  }

  @override
  String statsFixedBulkDoneVariable(int count) {
    return 'Changed $count back to variable.';
  }

  @override
  String get statsFixedBulkFailed => 'Couldn\'t change the fixed setting.';

  @override
  String get navMainMenu => 'Main menu';

  @override
  String get navNotificationsNew => 'Notifications, new notifications';

  @override
  String get dsNotificationBadge => 'New updates';

  @override
  String get dsQuantityDecrease => 'Decrease';

  @override
  String get dsQuantityIncrease => 'Increase';

  @override
  String get dsSliderMin => 'Minimum';

  @override
  String get dsSliderMax => 'Maximum';

  @override
  String dsAttachLifted(int n) {
    return 'Picked up item $n.';
  }

  @override
  String dsAttachAddedPhotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos',
      one: '1 photo',
    );
    return 'Attached $_temp0.';
  }

  @override
  String dsAttachAddedFiles(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n files',
      one: '1 file',
    );
    return 'Attached $_temp0.';
  }

  @override
  String dsAttachAddedItems(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return 'Attached $_temp0.';
  }

  @override
  String dsAttachUploaded(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return 'Uploaded $_temp0.';
  }

  @override
  String dsAttachFailedCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0 couldn\'t be uploaded.';
  }

  @override
  String get dsAttachTitle => 'Attachments';

  @override
  String get dsAttachCamera => 'Take a photo';

  @override
  String get dsAttachGallery => 'Choose from album';

  @override
  String get dsAttachFiles => 'Choose files';

  @override
  String dsAttachMoved(int n) {
    return 'Moved to position $n.';
  }

  @override
  String get dsAttachPreviewImage => 'View larger';

  @override
  String get dsAttachOpen => 'Open';

  @override
  String get dsAttachMakeCover => 'Set as cover';

  @override
  String get dsAttachMoveForward => 'Move earlier';

  @override
  String get dsAttachMoveBack => 'Move later';

  @override
  String get dsAttachUploading => 'Uploading';

  @override
  String dsAttachUploadingPercent(String percent) {
    return 'Uploading $percent';
  }

  @override
  String get dsAttachUploadFailed => 'Upload failed';

  @override
  String get dsAttachDefaultLabel => 'Files';

  @override
  String get dsAttachSuffix => 'attachments';

  @override
  String dsAttachSuffixCount(String count) {
    return 'attachments, $count';
  }

  @override
  String get dsAttachPickFiles => 'Choose files';

  @override
  String dsAttachRetryNamed(String name) {
    return 'Retry $name';
  }

  @override
  String get dsAttachRetry => 'Retry';

  @override
  String dsAttachRemoveNamed(String name) {
    return 'Remove $name';
  }

  @override
  String get dsAvatarUploading => 'Uploading profile photo';

  @override
  String dsDeltaSentenceUp(String text, String value, String basis) {
    return 'Up $value $text';
  }

  @override
  String dsDeltaSentenceDown(String text, String value, String basis) {
    return 'Down $value $text';
  }

  @override
  String dsDeltaSentenceFlat(String text, String basisWith) {
    return 'No change $text';
  }

  @override
  String dsDeltaSentenceUpBare(String value) {
    return 'Up $value';
  }

  @override
  String dsDeltaSentenceDownBare(String value) {
    return 'Down $value';
  }

  @override
  String get dsDeltaSentenceFlatBare => 'No change';

  @override
  String dsDeltaSentenceAmount(String sentence, String amount) {
    return '$sentence ($amount)';
  }

  @override
  String get dsDeltaNone => 'No change';

  @override
  String get dsChartHeatValue => 'Spending';

  @override
  String get dsChartHeatNone => 'None';

  @override
  String get dsChartLegend => 'Legend';

  @override
  String dsSwipeMore(String row) {
    return 'More for $row';
  }

  @override
  String get dsColorRed => 'Red';

  @override
  String get dsColorOrange => 'Orange';

  @override
  String get dsColorYellow => 'Yellow';

  @override
  String get dsColorGreen => 'Green';

  @override
  String get dsColorBlue => 'Blue';

  @override
  String get dsColorIndigo => 'Indigo';

  @override
  String get dsColorViolet => 'Violet';

  @override
  String get dsColorPink => 'Pink';

  @override
  String get dsColorBrown => 'Brown';

  @override
  String get dsColorGray => 'Gray';

  @override
  String get dsColorCurrent => 'Current color';

  @override
  String get dsColorAuto => 'Auto';

  @override
  String get dsIconTitle => 'Icon';

  @override
  String get dsIconSearch => 'Search icons';

  @override
  String get dsIconSearchPlaceholder => 'Search icon names';

  @override
  String get dsIconCurrent => 'Current icon';

  @override
  String get dsIconEmptyDescription => 'Try another word or pick from a group.';

  @override
  String dsIconEmptyTitle(String query) {
    return 'No icons for \'$query\'';
  }

  @override
  String dsIconCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get dsIconTagFallback => 'Tag';

  @override
  String dsCategoryIconGroup(String group) {
    String _temp0 = intl.Intl.selectLogic(group, {
      'food': 'Food',
      'cafe': 'Cafe',
      'transport': 'Transport',
      'housing': 'Housing',
      'living': 'Living',
      'shopping': 'Shopping',
      'health': 'Health',
      'finance': 'Finance',
      'leisure': 'Leisure',
      'travel': 'Travel',
      'education': 'Education',
      'occasions': 'Occasions',
      'misc': 'Other',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String dsCategoryIconName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'utensils': 'Meal',
      'utensils_crossed': 'Eating out',
      'chef_hat': 'Cooking',
      'soup': 'Soup & stew',
      'salad': 'Salad',
      'sandwich': 'Sandwich',
      'pizza': 'Pizza',
      'hamburger': 'Burger',
      'drumstick': 'Chicken',
      'beef': 'Meat',
      'fish': 'Fish',
      'egg_fried': 'Eggs',
      'croissant': 'Bread',
      'cake_slice': 'Cake',
      'ice_cream_cone': 'Ice cream',
      'cookie': 'Snacks',
      'candy': 'Candy',
      'apple': 'Fruit',
      'carrot': 'Vegetables',
      'popcorn': 'Popcorn',
      'milk': 'Milk',
      'wheat': 'Rice & grains',
      'shopping_basket': 'Groceries',
      'coffee': 'Coffee',
      'cup_soda': 'Drinks',
      'glass_water': 'Water',
      'beer': 'Beer',
      'wine': 'Wine',
      'martini': 'Cocktails',
      'bean': 'Coffee beans',
      'bus': 'Bus',
      'train_front': 'Subway',
      'tram_front': 'Tram',
      'car': 'Car',
      'car_taxi_front': 'Taxi',
      'fuel': 'Fuel',
      'circle_parking': 'Parking',
      'plane': 'Flights',
      'ship': 'Ferry',
      'bike': 'Bicycle',
      'ticket': 'Tickets',
      'route': 'Route',
      'house': 'Home',
      'building': 'Apartment',
      'key_round': 'Keys',
      'zap': 'Electricity',
      'droplet': 'Tap water',
      'flame': 'Gas',
      'wifi': 'Internet',
      'smartphone': 'Phone',
      'tv': 'TV',
      'sofa': 'Furniture',
      'bed': 'Bed',
      'lamp': 'Lighting',
      'wrench': 'Repairs',
      'paint_roller': 'Interior',
      'shopping_cart': 'Household goods',
      'spray_can': 'Detergent',
      'washing_machine': 'Laundry',
      'scissors': 'Beauty',
      'sparkles': 'Cleaning',
      'trash_2': 'Trash',
      'package': 'Parcels',
      'mail': 'Mail',
      'umbrella': 'Umbrella',
      'baby': 'Childcare',
      'dog': 'Dog',
      'cat': 'Cat',
      'paw_print': 'Pets',
      'flower': 'Flowers',
      'sprout': 'Plants',
      'shopping_bag': 'Shopping',
      'shirt': 'Clothes',
      'glasses': 'Glasses',
      'watch': 'Watch',
      'gem': 'Jewelry',
      'gift': 'Gifts',
      'store': 'Store',
      'laptop': 'Electronics',
      'headphones': 'Earphones',
      'camera': 'Camera',
      'book': 'Books',
      'backpack': 'Bags',
      'heart_pulse': 'Clinic',
      'hospital': 'Hospital',
      'pill': 'Medicine',
      'stethoscope': 'Checkup',
      'syringe': 'Injection',
      'dumbbell': 'Fitness',
      'activity': 'Activity',
      'heart': 'Health',
      'smile': 'Dentist',
      'eye': 'Eye care',
      'wallet': 'Wallet',
      'banknote': 'Cash',
      'coins': 'Coins',
      'piggy_bank': 'Savings',
      'credit_card': 'Card',
      'landmark': 'Bank',
      'receipt': 'Receipt',
      'percent': 'Interest',
      'trending_up': 'Investment',
      'chart_line': 'Stocks',
      'hand_coins': 'Loan',
      'shield_check': 'Insurance',
      'calculator': 'Tax',
      'briefcase': 'Work',
      'arrow_left_right': 'Transfer',
      'repeat': 'Subscription',
      'film': 'Movies',
      'clapperboard': 'Video',
      'music': 'Music',
      'gamepad_2': 'Games',
      'drama': 'Shows',
      'palette': 'Art',
      'book_open': 'Reading',
      'tent': 'Camping',
      'mountain': 'Hiking',
      'waves_horizontal': 'Swimming',
      'trophy': 'Sports',
      'guitar': 'Instruments',
      'party_popper': 'Party',
      'dice_5': 'Board games',
      'puzzle': 'Hobbies',
      'luggage': 'Travel',
      'hotel': 'Lodging',
      'map': 'Sightseeing',
      'map_pin': 'Places',
      'globe': 'Overseas',
      'tree_palm': 'Resort',
      'graduation_cap': 'Education',
      'school': 'School',
      'pencil': 'Stationery',
      'notebook_pen': 'Study',
      'library': 'Library',
      'languages': 'Languages',
      'cake': 'Birthday',
      'heart_handshake': 'Family events',
      'hand_heart': 'Donation',
      'users': 'Meetups',
      'church': 'Religion',
      'mail_open': 'Invitation',
      'tag': 'Tag',
      'star': 'Star',
      'bookmark': 'Bookmark',
      'box': 'Box',
      'folder': 'Folder',
      'ellipsis': 'Others',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String dsCategoryIconAliases(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'utensils': 'food, dining, restaurant, lunch, dinner, eat',
      'utensils_crossed': 'restaurant, dine out, eatery',
      'chef_hat': 'home cooking, chef, kitchen',
      'soup': 'stew, korean food, broth',
      'salad': 'vegetables, diet, healthy food',
      'sandwich': 'bread, quick meal, brunch',
      'pizza': 'delivery, late-night snack',
      'hamburger': 'hamburger, fast food',
      'drumstick': 'fried chicken, poultry, late-night snack, delivery',
      'beef': 'butcher, beef, pork, bbq',
      'fish': 'seafood, sashimi, sushi',
      'egg_fried': 'egg, breakfast',
      'croissant': 'bakery, pastry, croissant',
      'cake_slice': 'dessert, birthday',
      'ice_cream_cone': 'dessert, frozen treat',
      'cookie': 'snack, cookie, biscuit',
      'candy': 'snack, sweets, jelly, chocolate',
      'apple': 'apple, produce',
      'carrot': 'carrot, veggies, produce',
      'popcorn': 'snack, cinema',
      'milk': 'dairy',
      'wheat': 'rice, wheat, grain',
      'shopping_basket': 'supermarket, market, grocery',
      'coffee': 'cafe, americano, latte, drink, starbucks',
      'cup_soda': 'soda, juice, cola, beverage',
      'glass_water': 'bottled water, water purifier',
      'beer': 'alcohol, pub, liquor',
      'wine': 'alcohol, liquor',
      'martini': 'alcohol, bar, liquor',
      'bean': 'beans, roastery',
      'bus': 'public transport, transit, fare, city bus',
      'train_front': 'metro, train, public transport, fare',
      'tram_front': 'light rail, streetcar',
      'car': 'vehicle, driving',
      'car_taxi_front': 'cab, ride',
      'fuel': 'gas, gas station, gasoline, diesel, petrol',
      'circle_parking': 'parking lot, parking fee',
      'plane': 'airplane, airline, plane ticket, travel',
      'ship': 'ship, boat, cruise',
      'bike': 'bike, cycling',
      'ticket': 'ticket, train ticket, pass',
      'route': 'commute, directions, getting around',
      'house': 'house, housing, rent, maintenance fee, lease',
      'building': 'building, condo, studio',
      'key_round': 'deposit, lease, contract',
      'zap': 'electric bill, power, lightning',
      'droplet': 'water, water bill, utilities',
      'flame': 'heating, gas bill, city gas',
      'wifi': 'wi-fi, wifi, telecom, internet bill',
      'smartphone': 'phone bill, mobile, cell phone, plan',
      'tv': 'television, broadcast, cable, iptv',
      'sofa': 'interior, sofa, couch',
      'bed': 'furniture, bedding',
      'lamp': 'lamp, light',
      'wrench': 'tools, fix, maintenance',
      'paint_roller': 'wallpaper, paint, remodeling, decor',
      'shopping_cart': 'supermarket, groceries, essentials',
      'spray_can': 'cleaning, cleaner, household goods',
      'washing_machine': 'washing, dry cleaning, laundromat',
      'scissors': 'hair salon, hair, barber, haircut',
      'sparkles': 'clean, tidy, organizing',
      'trash_2': 'garbage, recycling, waste',
      'package': 'delivery, shipping, package, post office',
      'mail': 'letter, registered mail, post',
      'umbrella': 'rain, rainy season',
      'baby': 'baby, diapers, formula, kids',
      'dog': 'puppy, pet, pets',
      'cat': 'kitten, pet, pets',
      'paw_print': 'pet, vet, pet food',
      'flower': 'florist, flower shop, bouquet',
      'sprout': 'plant, flowerpot, gardening, garden',
      'shopping_bag': 'purchase, shopping bag, online shopping',
      'shirt': 'clothing, fashion, apparel',
      'glasses': 'lenses, optician, eyewear',
      'watch': 'wristwatch',
      'gem': 'accessories, earrings, ring',
      'gift': 'gift, present, anniversary, birthday gift',
      'store': 'shop, convenience store',
      'laptop': 'laptop, computer, appliances',
      'headphones': 'headphones, earbuds, audio',
      'camera': 'photo, photography',
      'book': 'book, bookstore',
      'backpack': 'bag, backpack',
      'heart_pulse': 'medical, doctor, health',
      'hospital': 'emergency, inpatient',
      'pill': 'pharmacy, supplements, prescription',
      'stethoscope': 'medical exam, health check, doctor',
      'syringe': 'shot, vaccine, vaccination',
      'dumbbell': 'gym, workout, exercise, pt',
      'activity': 'exercise, tracking, heart rate, health',
      'heart': 'heart, like, love, wellbeing',
      'smile': 'teeth, dental, scaling, smile',
      'eye': 'eye doctor, vision, eyes',
      'wallet': 'salary, pay, allowance, cash, money',
      'banknote': 'money, bills, withdrawal',
      'coins': 'change, allowance, points',
      'piggy_bank': 'saving, deposit, savings account, piggy bank, goal',
      'credit_card': 'credit card, debit card, card bill',
      'landmark': 'finance, account, remittance',
      'receipt': 'tax, utility bill, invoice',
      'percent': 'discount, interest rate, fee',
      'trending_up': 'investing, stocks, returns, side income',
      'chart_line': 'securities, investment, chart, shares',
      'hand_coins': 'debt, repayment, installment',
      'shield_check': 'coverage, premium',
      'calculator': 'tax return, settlement, calculate',
      'briefcase': 'business, office, business trip, job, salary',
      'arrow_left_right': 'remittance, bank transfer, send money',
      'repeat': 'recurring payment, membership, autopay',
      'film': 'cinema, movie theater, film',
      'clapperboard': 'ott, netflix, streaming, videos',
      'music': 'streaming, concert, songs',
      'gamepad_2': 'gaming, console, pc cafe, video games',
      'drama': 'theater, musical, play, culture',
      'palette': 'exhibition, painting, hobby',
      'book_open': 'book, books, e-book',
      'tent': 'outdoors, glamping',
      'mountain': 'mountain, trekking',
      'waves_horizontal': 'sea, beach, pool, water play',
      'trophy': 'game, match, tournament',
      'guitar': 'guitar, music, lessons',
      'party_popper': 'gathering, celebration',
      'dice_5': 'dice, tabletop, play',
      'puzzle': 'hobby, puzzle, play',
      'luggage': 'luggage, suitcase, vacation, trip',
      'hotel': 'hotel, accommodation, stay, airbnb',
      'map': 'map, tour',
      'map_pin': 'location, pin, place',
      'globe': 'abroad, international travel, currency exchange',
      'tree_palm': 'beach, vacation, holiday',
      'graduation_cap': 'tuition, academy, university, college',
      'school': 'tuition',
      'pencil': 'writing, school supplies',
      'notebook_pen': 'lecture, class, online course',
      'library': 'reading room, study room',
      'languages': 'foreign language, english, language school',
      'cake': 'anniversary, party',
      'heart_handshake': 'wedding gift, condolence money, wedding, funeral',
      'hand_heart': 'charity, sponsorship, offering',
      'users': 'dues, friends, club, group',
      'church': 'offering, church, cathedral, temple',
      'mail_open': 'wedding invitation, invite, wedding',
      'tag': 'other, category, label',
      'star': 'favorite, important',
      'bookmark': 'mark, saved',
      'box': 'item, stuff, other',
      'folder': 'group, other',
      'ellipsis': 'other, etc, more, misc',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get dsTimeTitle => 'Select time';

  @override
  String get dsTimePeriod => 'AM/PM';

  @override
  String get dsTimeHour => 'Hour';

  @override
  String get dsTimeMinute => 'Minute';

  @override
  String get dsTimeAm => 'AM';

  @override
  String get dsTimePm => 'PM';

  @override
  String get dsDateRoot => 'Select date';

  @override
  String get dsDatePrevMonth => 'Previous month';

  @override
  String get dsDateNextMonth => 'Next month';

  @override
  String get dsDateYear => 'Year';

  @override
  String get dsDateMonth => 'Month';

  @override
  String get dsDateReadOnlyStart => 'Read-only start date';

  @override
  String get dsDatePresets => 'Quick ranges';

  @override
  String get dsDateToday => 'today';

  @override
  String dsTabPosition(int index, int count) {
    return 'Tab $index of $count';
  }

  @override
  String get dsDatePresetThisWeek => 'This week';

  @override
  String get dsDatePresetThisMonth => 'This month';

  @override
  String get dsDatePresetLastMonth => 'Last month';

  @override
  String get dsDatePresetLast7 => 'Last 7 days';

  @override
  String get dsDatePresetLast30 => 'Last 30 days';

  @override
  String get dsDatePresetLast3M => 'Last 3 months';

  @override
  String get dsDatePresetLast6M => 'Last 6 months';

  @override
  String get dsDatePresetLast1Y => 'Last year';

  @override
  String get dsDatePresetThisYear => 'This year';

  @override
  String get apiErrorServer =>
      'We couldn\'t complete the request. Please try again in a moment.';

  @override
  String get networkErrOffline =>
      'You\'re offline. Check your connection and try again.';

  @override
  String get networkErrServer =>
      'Couldn\'t connect to the server. Please try again in a moment.';

  @override
  String get networkErrOfflineShort => 'You\'re offline.';

  @override
  String get networkErrServerShort => 'Couldn\'t connect to the server.';

  @override
  String get dsResultSectionOfflineDescription =>
      'Check your internet connection and try again.';

  @override
  String get dsInfiniteListError => 'Couldn\'t load more.';

  @override
  String get dsInfiniteListErrorOffline =>
      'Couldn\'t load more. Check your internet connection.';

  @override
  String get dsInfiniteListEnd => 'You\'ve reached the end.';

  @override
  String get dsPullToRefreshLabel => 'Refreshing';

  @override
  String get dsPullToRefreshFailed => 'Couldn\'t refresh.';

  @override
  String get dsCommonRetry => 'Try again';

  @override
  String get cardListLoadFailed => 'Couldn\'t load cards';

  @override
  String get cardListEnd => 'You\'ve seen all the cards.';

  @override
  String get txmCalendarToggle => 'Month calendar';

  @override
  String get expFilteredEmpty => 'No transactions match';

  @override
  String get expFilteredEmptyDesc => 'Change or clear the filters.';

  @override
  String get expFilterMatchAllDesc =>
      'Only transactions that meet every active filter';

  @override
  String get expFilterMatchAnyDesc =>
      'Transactions that meet any active filter';

  @override
  String get expFilterModeInclude => 'Only selected';

  @override
  String get expFilterModeExclude => 'All except selected';

  @override
  String get expFilterPeriodPick => 'Pick a period';

  @override
  String expFilterClearOne(String name) {
    return 'Clear $name';
  }

  @override
  String expFilterModeGroup(String name) {
    return 'How to pick $name';
  }

  @override
  String get expLoadErrorDesc => 'Please try again in a moment.';

  @override
  String get statsNoMonthlyData => 'No monthly data';

  @override
  String get statsLoadFailedCategory => 'Couldn\'t load spending by category';

  @override
  String get statsLoadFailedMerchant => 'Couldn\'t load top merchants';

  @override
  String get statsLoadFailedHeatmap =>
      'Couldn\'t load spending by day and time';

  @override
  String get statsLoadFailedTrend => 'Couldn\'t load the trend';

  @override
  String get statsLoadFailedCompare => 'Couldn\'t load the comparison';

  @override
  String get statsLoadFailedWeekday => 'Couldn\'t load spending by weekday';

  @override
  String get statsLoadFailedFixed =>
      'Couldn\'t load fixed and variable spending';

  @override
  String get statsFixedBulkLoadFailed => 'Couldn\'t load transactions';

  @override
  String get statsCompareSame => 'Same as the previous period.';

  @override
  String statsChartDonutName(String period, String total) {
    return '$period spending by category, total $total';
  }

  @override
  String statsChartHeatName(String period, String total) {
    return '$period spending by day and time, total $total';
  }

  @override
  String get statsChartHeatValue => 'Spending';

  @override
  String statsChartTrendName(String period, String income, String expense) {
    return '$period income and spending trend, income $income · spending $expense';
  }

  @override
  String statsChartSavingsName(String period, String unit) {
    return '$period $unit';
  }

  @override
  String statsChartCatTrendName(String period) {
    return '$period monthly spending of top categories';
  }

  @override
  String statsChartWeekdayName(String period) {
    return '$period spending by weekday compared';
  }

  @override
  String statsChartFixedName(String kind) {
    return 'Monthly fixed and variable $kind';
  }

  @override
  String get statsTableDate => 'Date';

  @override
  String get statsTableMonth => 'Month';

  @override
  String get statsTableTime => 'Time of day';

  @override
  String get statsTableWeekday => 'Weekday';

  @override
  String statsPeriodButtonAria(String period) {
    return 'Change period ($period)';
  }

  @override
  String get statsTabsAria => 'Statistics views';

  @override
  String get tdmFilterOn => 'Filter, applied';

  @override
  String todoCheckName(String title) {
    return 'Complete $title';
  }

  @override
  String todoCheckNameOverdue(String title) {
    return 'Complete $title, overdue';
  }

  @override
  String get todoMemoTag => 'Note';

  @override
  String tdmCellLeft(String date, int count) {
    return '$date, $count to do';
  }

  @override
  String tdmCellCollected(String date) {
    return '$date, constellation collected';
  }

  @override
  String tdmCellMissed(String date) {
    return '$date, missed day';
  }

  @override
  String tdmCellDone(String date) {
    return '$date, all done';
  }

  @override
  String get tdmLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get todoToggleFailed =>
      'Couldn\'t update the to-do. Please try again in a moment.';

  @override
  String get todoDetailOverdue => 'Overdue';

  @override
  String get todoDueDatePlaceholder => 'Select due date';

  @override
  String get todoTagEmptyHint => 'Create tags in Settings › To-do tags.';

  @override
  String ttagEmptyHint(String label) {
    return 'Create your first tag with $label.';
  }

  @override
  String get todoDueClear => 'Clear due date';

  @override
  String get ttagNameRequired => 'Please enter a name.';

  @override
  String get ttagNameTooLong => 'Keep the name under 12 characters.';

  @override
  String get ttagNameDuplicate => 'A tag with that name already exists.';

  @override
  String get assetPickInstitutionTitle => 'Choose institution';

  @override
  String get assetPickBrokerTitle => 'Choose brokerage';

  @override
  String get assetInstitutionPlaceholder => 'Select institution';

  @override
  String get assetCardPlaceholder => 'Select card';

  @override
  String get assetPickCardTitle => 'Choose card';

  @override
  String get assetCardEmptyHint => 'Try searching by issuer name too.';

  @override
  String assetSearchEmpty(String query) {
    return 'No results for \'$query\'';
  }

  @override
  String get assetSearchFailed => 'Couldn\'t load search results';

  @override
  String get assetAddStock => 'Add stock';

  @override
  String get assetFormFirstTitle => 'What would you like to add?';

  @override
  String get assetFormPickKindError => 'Choose what to add.';

  @override
  String assetFormTitleAdd(String kind) {
    return 'Add $kind';
  }

  @override
  String assetFormTitleEdit(String kind) {
    return 'Edit $kind';
  }

  @override
  String get assetFormKindLabel => 'Type';

  @override
  String get assetFormRulesGroup => 'Display settings';

  @override
  String get assetMemo => 'Memo';

  @override
  String assetOverLimitHelp(String amount) {
    return '$amount over the limit. It still saves — check the limit or the amount.';
  }

  @override
  String get assetBalanceAutoHelp =>
      'Calculated from holdings. Linked items reflect live prices when available.';

  @override
  String get assetHoldingsTotalLabel => 'Total holdings value';

  @override
  String get assetCashBalanceSeparateHelp =>
      'Counted separately from your holdings. Changes when you buy or sell.';

  @override
  String get assetHoldingQuantity => 'Quantity';

  @override
  String get assetHoldingValueLabel => 'Value';

  @override
  String get assetHoldingItemName => 'Item name';

  @override
  String assetHoldingRemoveOf(String name) {
    return 'Remove $name';
  }

  @override
  String get unlockVerifyFailed =>
      'Couldn\'t verify. Please try again in a moment.';

  @override
  String get unlockViewAmounts => 'View amounts';

  @override
  String get assetPaymentDayChangeAsk => 'Change the payment day?';

  @override
  String get assetFormErrCard => 'Choose a card.';

  @override
  String get assetFormErrPaymentDay => 'Choose a payment day.';

  @override
  String get assetNoPaymentAccount => 'No payment account';

  @override
  String get assetNoLinkedAccount => 'No linked account';

  @override
  String get unlockPasswordRequired => 'Enter your password.';

  @override
  String get stocksNoWatchlistDesc => 'Find a stock and tap the star.';

  @override
  String get stocksSectionMarket => 'Market';

  @override
  String get stocksSectionStocks => 'Stocks';

  @override
  String get stocksOrderbookTrades => 'Order book · trades';

  @override
  String get stocksVsPurchase => 'vs. purchase';

  @override
  String get stocksPurchaseBasis => 'purchase amount';

  @override
  String stocksWatchGroupTitle(String name, int count) {
    return '$name · $count';
  }

  @override
  String get stocksWatchGroupRenameItem => 'Rename';

  @override
  String stocksWatchGroupMore(String name) {
    return 'More for $name';
  }

  @override
  String get stocksWatchGroupEmpty => 'No stocks added yet';

  @override
  String stocksWatchGroupDeleteConfirmCount(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$name\" and its $count stocks will be deleted together.',
      one: '\"$name\" and its 1 stock will be deleted together.',
    );
    return '$_temp0 This can\'t be undone.';
  }

  @override
  String stocksWatchGroupDeleteConfirmEmpty(String name) {
    return '\"$name\" will be deleted. This can\'t be undone.';
  }

  @override
  String get stocksWatchPickGroup => 'Add to which group';

  @override
  String get stocksWatchToggleLabel => 'Add to watchlist';

  @override
  String get stocksPortfolioTitle => 'Portfolio breakdown';

  @override
  String get stocksPortfolioSub => 'Weight by stock · totals by currency';

  @override
  String stocksPortfolioCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stocks',
      one: '1 stock',
    );
    return '$_temp0';
  }

  @override
  String get stocksPortfolioNeedsFx =>
      'Load the exchange rate to see the breakdown';

  @override
  String get stocksFailInvest => 'Couldn\'t load your investments';

  @override
  String get stocksFailPortfolio => 'Couldn\'t load the portfolio breakdown';

  @override
  String get stocksFailMarket => 'Couldn\'t load market info';

  @override
  String get stocksFailHoldings => 'Couldn\'t load your holdings';

  @override
  String get stocksFailWatch => 'Couldn\'t load your watchlist';

  @override
  String get stocksFailRanking => 'Couldn\'t load rankings';

  @override
  String get stocksFailDaily => 'Couldn\'t load daily prices';

  @override
  String get stocksFailSearch => 'Couldn\'t load search results';

  @override
  String get stocksFailDesc => 'Please try again in a moment.';

  @override
  String get stocksSourceNotice =>
      'Toss Securities Open API · quotes may be delayed';

  @override
  String get stocksDisclaimerLine1 =>
      'Real-time quotes and prices apply once Toss Securities Open API is connected.';

  @override
  String get stocksDisclaimerLine2 =>
      'Quotes are for reference only. Actual orders require agreeing to the terms.';

  @override
  String stocksDailyVolume(String volume) {
    return 'Volume $volume';
  }

  @override
  String get stocksFxBasis => 'Base rate';

  @override
  String stocksDailyDate(int month, int day, String monthDay) {
    return '$monthDay';
  }

  @override
  String get stocksTradeSoon => 'Ordering will open soon.';

  @override
  String get stocksFailOrderbook => 'Couldn\'t load the order book';

  @override
  String get stocksFailTrades => 'Couldn\'t load trades';

  @override
  String get stocksFailInfo => 'Couldn\'t load basic info';

  @override
  String stocksRowAsk(String price, String qty) {
    return 'Ask $price, volume $qty';
  }

  @override
  String stocksRowBid(String price, String qty) {
    return 'Bid $price, volume $qty';
  }

  @override
  String stocksRowTrade(String time, String price, String qty) {
    return '$time, $price, quantity $qty';
  }

  @override
  String get stocksOrderbookTableName => 'Order book table';

  @override
  String get stocksTradesTableName => 'Trades table';

  @override
  String get stocksConnectEmptyTitle => 'Connect a brokerage';

  @override
  String get stocksConnectEmptyDesc =>
      'Connect your Toss Securities or Namu Securities key to see quotes and your holdings.';

  @override
  String get stocksConnectEmptyAction => 'Connect a brokerage';

  @override
  String get stockMarketKrEtc => 'Other (KR)';

  @override
  String get stockMarketUsEtc => 'Other (US)';

  @override
  String get stocksFailPrice => 'Couldn\'t load the price';

  @override
  String get namuKrwTotal => 'Total in KRW';

  @override
  String namuFxApplied(String rate) {
    return 'At FX $rate';
  }

  @override
  String get namuDomesticValue => 'Domestic value';

  @override
  String get namuOverseasValue => 'Overseas value';

  @override
  String namuCountSplit(int kr, int us) {
    return 'KR $kr · US $us';
  }

  @override
  String get namuFilterAll => 'All';

  @override
  String get namuFilterAria => 'Holdings market';

  @override
  String get namuFilterEmpty => 'No holdings in this market';

  @override
  String get namuFailDesc => 'There may be no account or no query permission.';

  @override
  String get namuDataNotice =>
      'Namu Securities Open API · quotes may be delayed';

  @override
  String get namuDonutNeedsFx => 'Cannot compute weights without an FX rate';

  @override
  String get stocksBuyingPowerKrw => 'Orderable · KRW';

  @override
  String get stocksBuyingPowerUsd => 'Orderable · USD';

  @override
  String get namuDepositUsd => 'Deposit · USD';

  @override
  String get stocksTodayQuote => 'Today\'s quotes';

  @override
  String get stocksOpenPrice => 'Open';

  @override
  String get stocksHighPrice => 'High';

  @override
  String get stocksLowPrice => 'Low';

  @override
  String get stocksInvestorTitle => 'Net buying by investor';

  @override
  String get stocksInvestorUnit => '▲ Net buy · ▼ Net sell · shares';

  @override
  String get stocksInvestorIndividual => 'Individual';

  @override
  String get stocksInvestorForeigner => 'Foreign';

  @override
  String get stocksInvestorInstitution => 'Institution';

  @override
  String get stocksInvestorEmpty => 'No investor trading data';

  @override
  String get stocksSector => 'Sector';

  @override
  String get stocksListedShares => 'Listed shares';

  @override
  String get stocksWarningInvestmentAttention => 'Investment attention';

  @override
  String get stocksMarketPre => 'Pre-market';

  @override
  String get stocksMarketAfter => 'After-market';

  @override
  String get stocksMarketDaytime => 'Daytime trading';

  @override
  String get stocksMarketSinglePrice => 'Single-price session';

  @override
  String get stocksMarketHalted => 'Temporarily closed';

  @override
  String get stocksMarketBeforeOpen => 'Before open';

  @override
  String get stocksFailToday => 'Couldn\'t load today\'s quotes';

  @override
  String get stocksFailInvestor => 'Couldn\'t load investor trading';

  @override
  String get namuFxUnavailableShort => 'No FX rate';

  @override
  String get recDefaultTitle => 'Recurring';

  @override
  String recGroupTitle(String kind, int count) {
    return '$kind $count';
  }

  @override
  String get recMonthLead => 'This month';

  @override
  String recRowNext(String date) {
    return 'Next $date';
  }

  @override
  String get recRowPaused => 'Paused';

  @override
  String get recRowFinished => 'Ended';

  @override
  String get recCycleDaily => 'Every day';

  @override
  String recCycleWeekly(String day) {
    return 'Every $day';
  }

  @override
  String recCycleMonthly(int day) {
    return 'Monthly on day $day';
  }

  @override
  String recCycleYearly(int month, int day, String monthDay) {
    return 'Yearly on $monthDay';
  }

  @override
  String recCountOf(int total, int done) {
    return '$done of $total';
  }

  @override
  String recUntilMonth(int year, int month, String yearMonth) {
    return 'Until $yearMonth';
  }

  @override
  String get recDowShort0 => 'Sun';

  @override
  String get recDowShort1 => 'Mon';

  @override
  String get recDowShort2 => 'Tue';

  @override
  String get recDowShort3 => 'Wed';

  @override
  String get recDowShort4 => 'Thu';

  @override
  String get recDowShort5 => 'Fri';

  @override
  String get recDowShort6 => 'Sat';

  @override
  String get recDowLong0 => 'Sunday';

  @override
  String get recDowLong1 => 'Monday';

  @override
  String get recDowLong2 => 'Tuesday';

  @override
  String get recDowLong3 => 'Wednesday';

  @override
  String get recDowLong4 => 'Thursday';

  @override
  String get recDowLong5 => 'Friday';

  @override
  String get recDowLong6 => 'Saturday';

  @override
  String get recDetailTitle => 'Recurring detail';

  @override
  String get recEndSentenceNone => 'repeats with no end date';

  @override
  String recEndSentenceDate(String date) {
    return 'repeats until $date';
  }

  @override
  String recEndSentenceCount(int total, int done) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total times',
      one: '1 time',
    );
    return 'repeats $_temp0 ($done done)';
  }

  @override
  String recSentenceLead(String cycle, String end) {
    return '$cycle, $end.';
  }

  @override
  String get recSentenceNextPre => 'Next is ';

  @override
  String get recSentenceNextPost => '.';

  @override
  String get recSentencePausedPre =>
      'It is paused. When you turn it back on, it skips the dates it missed and records ';

  @override
  String get recSentencePausedBold => 'from the next date';

  @override
  String get recSentencePausedPost => '.';

  @override
  String get recSentenceFinished => 'All the planned dates have been recorded.';

  @override
  String get recOn => 'On';

  @override
  String get recOff => 'Off';

  @override
  String recOnWithCount(int count) {
    return 'On · $count recorded';
  }

  @override
  String get recAutoLog => 'Auto-record';

  @override
  String get recAutoLogSub => 'Adds the transaction on its own that day.';

  @override
  String get recNotifyDayBefore => 'Day-before alert';

  @override
  String get recNotifyDayBeforeSub => 'Lets you know the day before.';

  @override
  String get recNextDatesTitle => 'Upcoming dates';

  @override
  String recNextDatesLine(String dates) {
    return 'Next dates — $dates';
  }

  @override
  String get recPause => 'Pause';

  @override
  String get recResume => 'Turn back on';

  @override
  String get recPausedBadge => 'Paused';

  @override
  String recMoreOf(String name) {
    return 'More actions for $name';
  }

  @override
  String recToastPaused(String name) {
    return 'Paused $name.';
  }

  @override
  String recToastResumed(String name) {
    return 'Turned $name back on.';
  }

  @override
  String recToastDeleted(String name) {
    return 'Deleted the $name recurring setting.';
  }

  @override
  String get recPauseFailed => 'Couldn\'t pause the recurrence.';

  @override
  String get recResumeFailed => 'Couldn\'t turn the recurrence back on.';

  @override
  String get recResumeBlockedDeletedAsset =>
      'This recurring transaction uses a deleted account, so choose another one.';

  @override
  String get recDeleteFailed => 'Couldn\'t delete the recurring setting.';

  @override
  String get recLoadFailed => 'Couldn\'t load recurring transactions';

  @override
  String get recEmptyTitle => 'No recurring transactions';

  @override
  String get recEmptyDesc =>
      'Register money that moves on set days, like subscriptions or rent, and it records itself that day.';

  @override
  String get recAddButton => 'Add recurring transaction';

  @override
  String get recTypeLabel => 'Type';

  @override
  String get recMerchantPlaceholderExpense => 'e.g. Maintenance fee';

  @override
  String get recMerchantPlaceholderIncome => 'e.g. Salary';

  @override
  String get recMemoPlaceholder => 'Write a note';

  @override
  String get recRepeatRow => 'Repeat';

  @override
  String get recStartDay => 'Start date';

  @override
  String get recEndRow => 'End';

  @override
  String get recEndDay => 'End date';

  @override
  String get recNoneValue => 'None';

  @override
  String get recEndNoneRadio => 'No end';

  @override
  String get recEndUntilDate => 'Until a date';

  @override
  String get recEndCountTimes => 'A number of times';

  @override
  String get recEndCountLabel => 'Times';

  @override
  String get recTimesUnit => 'times';

  @override
  String recEndValueDate(String date) {
    return 'Until $date';
  }

  @override
  String recEndValueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return '$_temp0';
  }

  @override
  String get recOnWhichDay => 'On which day';

  @override
  String get recOnWhichWeekday => 'On which weekday';

  @override
  String get recAtWhatTime => 'At what time';

  @override
  String get recYearlyHint =>
      'Records on the same date as the start date every year.';

  @override
  String recMonthDayNote(int day) {
    return 'In months without day $day, it records on the last day of the month.';
  }

  @override
  String recDayN(int day) {
    return 'Day $day';
  }

  @override
  String get recFreqDaily => 'Daily';

  @override
  String get recFreqWeekly => 'Weekly';

  @override
  String get recFreqMonthly => 'Monthly';

  @override
  String get recFreqYearly => 'Yearly';

  @override
  String get recErrAmount => 'Enter an amount.';

  @override
  String get recErrCategory => 'Choose a category.';

  @override
  String get recErrFrom => 'Choose the account to send from.';

  @override
  String get recErrTo => 'Choose the account to receive.';

  @override
  String get recErrEndBeforeStart => 'The end date is before the start date.';

  @override
  String recErrCountMax(int max) {
    return 'You can enter up to $max times.';
  }

  @override
  String get recErrInterestTooBig => 'Interest can\'t be more than the amount.';

  @override
  String get recErrAssetDeleted =>
      'This account was deleted. Choose another one.';

  @override
  String get recDeletedAssetBadge => 'Deleted';

  @override
  String recSelectOf(String field) {
    return 'Select $field';
  }

  @override
  String recNoneOf(String field) {
    return 'No $field';
  }

  @override
  String get recTransferFrom => 'Sending account';

  @override
  String get recTransferTo => 'Receiving account';

  @override
  String get recErrCountMin => 'Enter 1 or more.';

  @override
  String get recLeftSaveFailed => 'Couldn\'t save the recurring transaction.';

  @override
  String get recSaveFailed => 'Couldn\'t save. Please try again in a moment.';

  @override
  String get recNoAssets => 'There is no account to choose.';

  @override
  String get recDepositAccount => 'Deposit account';

  @override
  String get recIncomeMethod => 'Income method';

  @override
  String get expDetailMore => 'More';

  @override
  String expSplitValue(int count) {
    return 'Split into $count';
  }

  @override
  String expSplitHeader(int count) {
    return 'Split into $count';
  }

  @override
  String get expMerchantMonth => 'This month at this merchant';

  @override
  String get expRecentOnly => 'Showing the latest 5 only';

  @override
  String get expLinked => 'Linked';

  @override
  String get expSplitLoadFailed => 'Couldn\'t load the split items';

  @override
  String get expSplitLoadFailedDesc => 'Please try again in a moment.';

  @override
  String get txHistoryLoadFailed =>
      'Couldn\'t load the previous transactions info';

  @override
  String expRefundDateToday(String date) {
    return '$date · Today';
  }

  @override
  String expRefundDateHint(String date) {
    return 'You can pick a day from the transaction day ($date) to today.';
  }

  @override
  String get expRefundFailed =>
      'Couldn\'t mark it as refunded. Please try again in a moment.';

  @override
  String get expRefundCancelFailed => 'Couldn\'t undo the refund.';

  @override
  String get expTxDeleteFailed => 'Couldn\'t delete the transaction.';

  @override
  String get transferDeleteFailed => 'Couldn\'t delete the transfer.';

  @override
  String get transferDetailTitle => 'Transfer details';

  @override
  String get transferFromLabel => 'From account';

  @override
  String get transferToLabel => 'To account';

  @override
  String txfStepMeta(String current, String total) {
    return 'Step $current of $total';
  }

  @override
  String get txfTypeGroup => 'Transaction type';

  @override
  String get txfEntryRequired => 'Enter an amount.';

  @override
  String txfCurrencyChip(String code) {
    return 'Currency, $code';
  }

  @override
  String get txfPresetsTitle => 'Presets';

  @override
  String txfPresetApplied(String name) {
    return '$name applied';
  }

  @override
  String get txfNoPresets =>
      'No saved presets yet. Enter values and tap “Save current input” to create one.';

  @override
  String get txfPresetLoadFailed => 'Couldn\'t load presets.';

  @override
  String txfEmptyPresetHint(String name) {
    return 'The “$name” preset has no amount. Enter one and press Next.';
  }

  @override
  String txfReceiveAmount(String amount) {
    return 'Amount received ≈ $amount';
  }

  @override
  String get txfShowAll => 'See all';

  @override
  String get txfNone => 'None';

  @override
  String get txfNoAccountOption => 'No account or card';

  @override
  String get txfNoMethodOption => 'No payment method';

  @override
  String get txfErrCategory => 'Choose a category.';

  @override
  String get txfErrFrom => 'Choose the account to send from.';

  @override
  String get txfErrTo => 'Choose the account to send to.';

  @override
  String get txfErrFx => 'Enter the exchange rate or the ₩ amount.';

  @override
  String get txfErrInterest => 'Interest can\'t be more than the amount.';

  @override
  String get txfSplitsLoading =>
      'Loading the split items. Try again in a moment.';

  @override
  String get txfLeftExpense => 'Couldn\'t save the transaction.';

  @override
  String get txfLeftTransfer => 'Couldn\'t save the transfer.';

  @override
  String get txfSaveFailed => 'Couldn\'t save. Please try again in a moment.';

  @override
  String get txfAssetLoadFailed => 'Couldn\'t load accounts and cards';

  @override
  String get txfNoPickableAsset =>
      'No account or card fits this payment method.';

  @override
  String txfFxHint(String local, String code, String rate, String krw) {
    return '$local $code × $rate = $krw';
  }

  @override
  String get txfKrwAmount => 'Amount (₩)';

  @override
  String txfInstallmentValue(String months, String amount) {
    return '$months months · About $amount a month';
  }

  @override
  String get txfSplitMismatchTitle => 'The split items don\'t match the amount';

  @override
  String txfSplitMismatchBody(String total, String sum, String diffText) {
    return 'New total $total · Split total $sum — $diffText';
  }

  @override
  String txfSplitOver(String diff) {
    return '$diff over.';
  }

  @override
  String txfSplitShort(String diff) {
    return '$diff short.';
  }

  @override
  String get txfMatchSplits => 'Adjust split items';

  @override
  String get txfSaveSplitAndSave => 'Adjust split items & save';

  @override
  String get txfSmsStepTitle => 'Paste a payment text';

  @override
  String get txfSmsHelp =>
      'Paste the payment text from your card company as it is. The amount, merchant and time it finds are filled in.';

  @override
  String get txfPresetAmountEmpty => 'Left empty';

  @override
  String get txfPresetAmountHint =>
      'If left empty, you enter the amount each time you use it.';

  @override
  String get txfPresetNameRequired => 'Enter a preset name.';

  @override
  String get txfPresetNeedParties =>
      'Choose the sending and receiving accounts first.';

  @override
  String get txfPresetNeedCategory => 'Choose a category first.';

  @override
  String get txfPresetNoMerchant => 'No details';

  @override
  String txfPresetSaved(String name) {
    return 'Saved the $name preset.';
  }

  @override
  String get txfPresetNameTooLong => 'Keep the name within 12 characters.';

  @override
  String get txfMemoStepTitle => 'Memo';

  @override
  String get txfTimeTitle => 'Time';

  @override
  String get txfNoCategory => 'No category';

  @override
  String get txfNoDepositAccount => 'No deposit account';

  @override
  String get txfNoIncomeMethod => 'No income method';

  @override
  String get txfNoPickableDepositAsset =>
      'No deposit account matches this income method.';

  @override
  String get txfSelectFrom => 'Select the sending account';

  @override
  String get txfSelectTo => 'Select the receiving account';

  @override
  String get txfDeletedAsset => 'Deleted account';

  @override
  String get txfDeletedCategory => 'Deleted category';

  @override
  String get expSplitSourceNote => 'Original transaction';

  @override
  String expSplitOldTotal(String amount) {
    return 'Old total $amount';
  }

  @override
  String expSplitItemsHeader(int count) {
    return 'Split into $count';
  }

  @override
  String expSplitItemTitle(int n) {
    return 'Item $n';
  }

  @override
  String get expSplitAddItem => 'Add item';

  @override
  String get expSplitDropItem => 'Remove this item';

  @override
  String get expSplitItemName => 'Name';

  @override
  String get expSplitItemNamePh => 'Item name';

  @override
  String expSplitItemHelp(String rest, String total) {
    return 'Other items $rest · Total $total';
  }

  @override
  String get expSplitRemaining => 'Remaining';

  @override
  String expSplitShortBy(String amount) {
    return '$amount short';
  }

  @override
  String expSplitOverBy(String amount) {
    return '$amount over';
  }

  @override
  String get expSplitReconcileTitle =>
      'The total changed, so the split needs to match';

  @override
  String expSplitReconcileShort(String sum, String total, String diff) {
    return 'Split total $sum · New total $total — $diff short.';
  }

  @override
  String expSplitReconcileOver(String sum, String total, String diff) {
    return 'Split total $sum · New total $total — $diff over.';
  }

  @override
  String get expSplitActProportional => 'Proportional';

  @override
  String get expSplitActLargest => 'Apply to largest';

  @override
  String get expSplitActAdjust => 'Adjustment item';

  @override
  String get expSplitErrRemain => 'Make the remaining amount ₩0.';

  @override
  String get expSplitErrCount => 'Add at least two items.';

  @override
  String get expSplitRemoveAll => 'Undo split';

  @override
  String get expSplitRemoveTitle => 'Undo this split?';

  @override
  String get expSplitRemoveBody =>
      'All split items are removed and it goes back to one transaction.';

  @override
  String get expSplitRemoveAction => 'Undo split';

  @override
  String get expSplitRemoveFailed => 'Couldn\'t undo the split.';

  @override
  String get expSplitSaveFailed =>
      'Couldn\'t save. Please try again in a moment.';

  @override
  String get dutchMeIncludeTitle => 'Include me';

  @override
  String get dutchMeIncludeOn => 'My share is counted too';

  @override
  String dutchParticipantsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count participants',
      one: '1 participant',
    );
    return '$_temp0';
  }

  @override
  String dutchChipRemove(String name) {
    return 'Remove $name';
  }

  @override
  String get dutchNameEmptyErr => 'Enter a name.';

  @override
  String get dutchMethodHeader => 'How to split';

  @override
  String get dutchEqualSub => 'Equally';

  @override
  String get dutchRatioSub => 'By shares';

  @override
  String get dutchSharesHeader => 'Shares';

  @override
  String dutchSharesTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String get dutchPayerShort => 'Paid';

  @override
  String dutchRemainIncluded(String amount) {
    return 'Includes $amount left over';
  }

  @override
  String dutchRatioLabel(String name) {
    return '$name\'s share';
  }

  @override
  String get dutchRatioLabelMe => 'Your share';

  @override
  String get dutchNoteTitle => 'Memo';

  @override
  String get dutchNotePh => 'A note to keep with this split';

  @override
  String dutchPerPersonMe(String amount, String rest) {
    return '$amount · $rest is mine';
  }

  @override
  String get dutchErrNoOthers => 'Add someone to split with.';

  @override
  String dutchSharesShortErr(String amount) {
    return 'The shares are $amount short.';
  }

  @override
  String dutchSharesOverErr(String amount) {
    return 'The shares are $amount over.';
  }

  @override
  String get dutchSaveFailed =>
      'Couldn\'t create the split. Please try again in a moment.';

  @override
  String get expSplitErrRow =>
      'Give every item a category and an amount above ₩0.';

  @override
  String get dutchErrRatio => 'Shares must be numbers above 0.';

  @override
  String get dutchErrCustomEmpty => 'Enter an amount for every participant.';

  @override
  String get expRecurringOpenFailed => 'Couldn\'t open the repeat settings.';

  @override
  String get dateRangeSeparator => '–';

  @override
  String get percentUnderTenth => '<0.1%';

  @override
  String expCellLabel(String date, String parts) {
    return '$date, $parts';
  }

  @override
  String expCellOutPart(String amount) {
    return 'spent $amount';
  }

  @override
  String expCellInPart(String amount) {
    return 'income $amount';
  }

  @override
  String get expCellHidden => 'amount hidden';

  @override
  String get assistantName => 'Damda chatbot';

  @override
  String get assistantSettingsSection => 'Damda chatbot';

  @override
  String get assistantSettingsSwitch => 'Use Damda chatbot';

  @override
  String get assistantSettingsSwitchOff =>
      'Answers your questions from your own records';

  @override
  String assistantSettingsConsentAt(String time) {
    return 'Turned on $time';
  }

  @override
  String get assistantSettingsOffNote =>
      'Turning it off keeps your chat history and key';

  @override
  String get assistantSettingsMaskNote =>
      'To give exact amounts, answers don\'t hide amounts';

  @override
  String get assistantSettingsLoadError => 'Couldn\'t load chatbot settings';

  @override
  String get assistantSettingsTurnedOn => 'Damda chatbot is on.';

  @override
  String get assistantSettingsTurnedOff => 'Damda chatbot is off.';

  @override
  String get assistantKeyLabel => 'Anthropic key';

  @override
  String assistantKeyRegistered(String time) {
    return 'Added · $time';
  }

  @override
  String get assistantKeyRegisteredNoTime => 'Added';

  @override
  String get assistantKeyNone => 'Not added';

  @override
  String get assistantKeyAdd => 'Add key';

  @override
  String get assistantKeyDelete => 'Delete';

  @override
  String get assistantKeyDialogTitle => 'Add Anthropic key';

  @override
  String get assistantKeyReplaceTitle => 'Replace Anthropic key';

  @override
  String get assistantKeyFieldLabel => 'API key';

  @override
  String get assistantKeyPlaceholder => 'sk-ant-…';

  @override
  String get assistantKeyHelp => 'Paste a key that starts with sk-ant-.';

  @override
  String get assistantKeyWhere =>
      'You can create a key under API Keys in the Anthropic Console. Charges go to this key.';

  @override
  String get assistantKeyConsoleLink => 'Open Anthropic Console';

  @override
  String get assistantKeyShow => 'Show key';

  @override
  String get assistantKeyHide => 'Hide key';

  @override
  String get assistantKeyPaste => 'Paste';

  @override
  String get assistantKeySubmitAdd => 'Add';

  @override
  String get assistantKeySubmitReplace => 'Replace';

  @override
  String get assistantKeyChecking => 'Checking your key';

  @override
  String get assistantKeyInvalidFormat =>
      'Enter a key that starts with sk-ant-.';

  @override
  String get assistantKeyInvalidLength =>
      'The key length looks wrong. Check that nothing is missing.';

  @override
  String get assistantKeyPasteFailed =>
      'Couldn\'t paste. Paste into the field directly.';

  @override
  String get assistantKeyAdded => 'Key added.';

  @override
  String get assistantKeyReplaced => 'Key replaced.';

  @override
  String get assistantKeyDeleteTitle => 'Delete this key?';

  @override
  String get assistantKeyDeleteDesc =>
      'You won\'t be able to ask until you add a key again. Your chat history stays.';

  @override
  String get assistantKeyDeleted => 'Key deleted.';

  @override
  String get assistantLimitLabel => 'Daily cost limit';

  @override
  String assistantLimitHelp(String min, String max, String defaultLimit) {
    return '$min–$max · default $defaultLimit';
  }

  @override
  String assistantLimitOutOfRange(String min, String max) {
    return 'Set it between $min and $max';
  }

  @override
  String get assistantLimitBadFormat =>
      'Enter a number with up to two decimal places';

  @override
  String get assistantLimitReset => 'Reset';

  @override
  String get assistantLimitSave => 'Save';

  @override
  String get assistantLimitSaved => 'Daily cost limit updated.';

  @override
  String get assistantConsentTitle => 'Before you turn on Damda chatbot';

  @override
  String get assistantConsentB1 =>
      'Your question and the records needed to answer it (ledger and schedule) are sent to Anthropic.';

  @override
  String assistantConsentB2(String amount) {
    return 'Charges go to your own Anthropic key. The daily limit is $amount and you can change it in Settings.';
  }

  @override
  String get assistantConsentB3 =>
      'Chats are saved in Damda and deleted 90 days after your last question. You can turn it off and delete them anytime.';

  @override
  String get assistantConsentAgree => 'Agree and turn on';

  @override
  String get assistantConsentAgreeAgain => 'Agree';

  @override
  String get assistantConsentCancel => 'Cancel';

  @override
  String get assistantConsentAgain =>
      'The notice has changed. Please read it and agree again.';

  @override
  String get assistantErrAssist001 =>
      'Damda chatbot isn\'t available right now.';

  @override
  String get assistantErrAssist002 =>
      'Damda chatbot isn\'t available for this account.';

  @override
  String get assistantErrAssist003 =>
      'Damda chatbot is off. Turn it on in Settings.';

  @override
  String get assistantErrAssist004 =>
      'Please read and agree before turning it on.';

  @override
  String get assistantErrAssist005 =>
      'That doesn\'t look like a key. Enter one that starts with sk-ant-.';

  @override
  String get assistantErrAssist006 =>
      'Anthropic didn\'t accept this key. Please check it again.';

  @override
  String get assistantErrAssist007 =>
      'We couldn\'t check the key right now. Please try again in a moment.';

  @override
  String assistantErrAssist008(String min, String max) {
    return 'Set it between $min and $max, up to two decimal places.';
  }

  @override
  String get assistantErrAssist012 =>
      'The notice has changed. Please read it and agree again.';

  @override
  String get assistantErrUnknown =>
      'Something went wrong. Please try again in a moment.';

  @override
  String get assistantErrUnconfirmed =>
      'We couldn\'t confirm your Damda chatbot settings changed.';

  @override
  String get assistantFailTurnOn => 'Couldn\'t turn on Damda chatbot.';

  @override
  String get assistantFailTurnOff => 'Couldn\'t turn off Damda chatbot.';

  @override
  String get assistantFailKeyAdd => 'Couldn\'t add your Anthropic key.';

  @override
  String get assistantFailKeyReplace => 'Couldn\'t replace your Anthropic key.';

  @override
  String get assistantFailKeyDelete => 'Couldn\'t delete your Anthropic key.';

  @override
  String get assistantFailLimit =>
      'Couldn\'t change Damda chatbot\'s daily cost limit.';

  @override
  String get assistantFailConsent =>
      'Couldn\'t save your Damda chatbot agreement.';

  @override
  String get assistantFailLater => 'Please try again in a moment.';

  @override
  String get assistantConsentReview => 'Review notice';

  @override
  String get assistantEntryMoreDesc => 'Ask about your records';

  @override
  String get assistantChatHistory => 'Chats';

  @override
  String get assistantChatNewChat => 'New chat';

  @override
  String get assistantChatDeleteThis => 'Delete this chat';

  @override
  String get assistantChatInputLabel => 'Question';

  @override
  String get assistantChatPlaceholder => 'Ask Damda chatbot';

  @override
  String get assistantChatSend => 'Send';

  @override
  String assistantChatTooLong(String max) {
    return 'Keep it under $max characters';
  }

  @override
  String get assistantChatEmptyTitle => 'Ask about your budget';

  @override
  String get assistantChatEmptyDesc =>
      'I read your spending, budgets and schedule to answer. Answers are made with your own Anthropic key.';

  @override
  String get assistantChatExample1 => 'How much on food this month?';

  @override
  String get assistantChatExample2 => 'How do I set a budget?';

  @override
  String get assistantChatExample3 => 'What\'s on this week?';

  @override
  String get assistantChatCopy => 'Copy';

  @override
  String get assistantChatCopied => 'Answer copied.';

  @override
  String get assistantChatCopyFailed =>
      'Couldn\'t copy. Please try again in a moment.';

  @override
  String get assistantChatLoading => 'Loading the chat';

  @override
  String get assistantChatLoadError => 'Couldn\'t load this chat';

  @override
  String get assistantChatRetryLoad => 'Reload';

  @override
  String get assistantProgressCheck => 'Checking your question';

  @override
  String get assistantProgressThink => 'Thinking';

  @override
  String get assistantProgressDocs => 'Searching the guides';

  @override
  String get assistantProgressMyData => 'Reading your records';

  @override
  String get assistantProgressTool => 'Looking up more';

  @override
  String get assistantProgressWrite => 'Writing the answer';

  @override
  String get assistantProgressReview => 'Reviewing the answer';

  @override
  String get assistantChatClosedTurns =>
      'You can ask up to 20 questions in one chat. A new chat won\'t know what was said here.';

  @override
  String get assistantChatClosedOther =>
      'This chat has ended, so you can only view it. A new chat won\'t know what was said here.';

  @override
  String get assistantChatContinueNew => 'New chat on this topic';

  @override
  String get assistantChatOffTitle => 'Damda chatbot is off';

  @override
  String get assistantChatOffDesc =>
      'When it\'s on, your question and the records needed to answer it are sent to Anthropic with your key.';

  @override
  String get assistantChatOffAction => 'Turn on';

  @override
  String get assistantChatNoKeyTitle => 'Add your Anthropic key';

  @override
  String get assistantChatNoKeyDesc => 'Charges go to this key.';

  @override
  String get assistantChatErrKeyInvalid =>
      'Anthropic rejected your key. Please add it again.';

  @override
  String get assistantChatErrKeyLimited =>
      'Your Anthropic usage limit or balance has run out. Please check the Anthropic Console.';

  @override
  String assistantChatErrDailyCost(String amount, String time) {
    return 'You\'ve reached today\'s limit ($amount). You can ask again at $time.';
  }

  @override
  String assistantChatErrDailyCalls(String time) {
    return 'You\'ve used today\'s questions. You can ask again at $time.';
  }

  @override
  String get assistantChatErrCut =>
      'We didn\'t get an answer. Asking again may cost you once more.';

  @override
  String get assistantChatErrAssist009 =>
      'We couldn\'t reach Damda chatbot. Asking again may cost you once more.';

  @override
  String get assistantChatErrAssist011 =>
      'There are too many open chats right now. Please try again in a moment.';

  @override
  String get assistantChatErrTooMany =>
      'You\'re asking too quickly. Please try again in a moment.';

  @override
  String get assistantChatErrBusy =>
      'Damda chatbot is busy right now. Please try again in a moment.';

  @override
  String get assistantChatErrConversationBusy =>
      'The previous answer in this chat is still on its way. Ask again once it arrives.';

  @override
  String get assistantChatErrUnknownConversation =>
      'We couldn\'t find this chat. It was deleted or is more than 90 days old.';

  @override
  String get assistantChatErrRequest =>
      'We couldn\'t send your question. Please try again in a moment.';

  @override
  String get assistantChatRetry => 'Ask again';

  @override
  String get assistantChatReKey => 'Add key again';

  @override
  String get assistantChatGoSettings => 'Go to Settings';

  @override
  String get assistantHistoryDeleteAll => 'Delete all';

  @override
  String get assistantHistoryToday => 'Today';

  @override
  String get assistantHistoryClosed => 'View only';

  @override
  String get assistantHistoryEmpty => 'No chats yet';

  @override
  String get assistantHistoryRetention =>
      'Chats are deleted 90 days after your last question';

  @override
  String get assistantHistoryLoadError => 'Couldn\'t load your chats';

  @override
  String get assistantHistoryDelete => 'Delete';

  @override
  String get assistantHistoryCancel => 'Cancel';

  @override
  String get assistantHistoryDeleteTitle => 'Delete this chat?';

  @override
  String get assistantHistoryDeleteAllTitle => 'Delete all chats?';

  @override
  String get assistantHistoryDeleteDesc => 'This can\'t be undone.';

  @override
  String get assistantHistoryDeleted => 'Chat deleted.';

  @override
  String get assistantHistoryDeletedAll => 'All chats deleted.';

  @override
  String get assistantHistoryDeleteFailed => 'Couldn\'t delete the chat.';

  @override
  String assistantHistoryTurns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '$count question',
    );
    return '$_temp0';
  }

  @override
  String get assistantChatSources => 'Sources';
}
