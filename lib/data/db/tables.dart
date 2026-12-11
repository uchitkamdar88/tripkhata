import 'package:drift/drift.dart';

@TableIndex(name: 'idx_trips_start_date', columns: {#startDate})
class Trips extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get destination => text().nullable()();
  TextColumn get emoji => text()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text()();
  TextColumn get defaultSplitRule =>
      text().withDefault(const Constant('equal'))();
  BoolColumn get isEnded => boolean().withDefault(const Constant(false))();
  DateTimeColumn get endedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_members_trip', columns: {#tripId})
class Members extends Table {
  TextColumn get id => text()();
  TextColumn get tripId =>
      text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get contact => text().nullable()();
  BoolColumn get isOwner => boolean().withDefault(const Constant(false))();
  BoolColumn get isGuest => boolean().withDefault(const Constant(false))();
  IntColumn get avatarColorIndex =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_expenses_trip_date', columns: {#tripId, #expenseDate})
class Expenses extends Table {
  TextColumn get id => text()();
  TextColumn get tripId =>
      text().references(Trips, #id, onDelete: KeyAction.cascade)();
  TextColumn get expenseDate => text()();
  IntColumn get amountPaise => integer()();
  TextColumn get description => text()();
  TextColumn get category => text()();
  TextColumn get paymentMode => text()();
  TextColumn get note => text().nullable()();
  TextColumn get receiptPath => text().nullable()();
  TextColumn get splitType => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get createdBy => text()();
  TextColumn get updatedBy => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_payers_expense', columns: {#expenseId})
@TableIndex(name: 'idx_payers_member', columns: {#memberId})
class ExpensePayers extends Table {
  TextColumn get id => text()();
  TextColumn get expenseId =>
      text().references(Expenses, #id, onDelete: KeyAction.cascade)();
  TextColumn get memberId =>
      text().references(Members, #id, onDelete: KeyAction.restrict)();
  IntColumn get amountPaise => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_splits_expense', columns: {#expenseId})
@TableIndex(name: 'idx_splits_member', columns: {#memberId})
class ExpenseSplits extends Table {
  TextColumn get id => text()();
  TextColumn get expenseId =>
      text().references(Expenses, #id, onDelete: KeyAction.cascade)();
  TextColumn get memberId =>
      text().references(Members, #id, onDelete: KeyAction.restrict)();
  IntColumn get amountPaise => integer()();
  IntColumn get inputValue => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_settlements_trip', columns: {#tripId})
class Settlements extends Table {
  TextColumn get id => text()();
  TextColumn get tripId =>
      text().references(Trips, #id, onDelete: KeyAction.cascade)();
  @ReferenceName('outgoingSettlements')
  TextColumn get fromMemberId =>
      text().references(Members, #id, onDelete: KeyAction.restrict)();
  @ReferenceName('incomingSettlements')
  TextColumn get toMemberId =>
      text().references(Members, #id, onDelete: KeyAction.restrict)();
  IntColumn get amountPaise => integer()();
  TextColumn get status => text()();
  DateTimeColumn get paidAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppPrefs extends Table {
  TextColumn get id => text()();
  TextColumn get profileName => text().nullable()();
  IntColumn get profileAvatarIndex =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get profileCreatedAt => dateTime().nullable()();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  DateTimeColumn get lastBackupAt => dateTime().nullable()();
  TextColumn get lastPayerMemberId => text().nullable()();
  TextColumn get lastCategory => text().nullable()();
  TextColumn get lastPaymentMode => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
