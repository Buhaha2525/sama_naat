// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'base_locale.dart';

// ignore_for_file: type=lint
class $OperationsEnAttenteTable extends OperationsEnAttente
    with TableInfo<$OperationsEnAttenteTable, OperationEnAttente> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OperationsEnAttenteTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _genreMeta = const VerificationMeta('genre');
  @override
  late final GeneratedColumn<String> genre = GeneratedColumn<String>(
    'genre',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contenuMeta = const VerificationMeta(
    'contenu',
  );
  @override
  late final GeneratedColumn<String> contenu = GeneratedColumn<String>(
    'contenu',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _creeeLeMeta = const VerificationMeta(
    'creeeLe',
  );
  @override
  late final GeneratedColumn<DateTime> creeeLe = GeneratedColumn<DateTime>(
    'creee_le',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _essaisMeta = const VerificationMeta('essais');
  @override
  late final GeneratedColumn<int> essais = GeneratedColumn<int>(
    'essais',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, genre, contenu, creeeLe, essais];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'operations_en_attente';
  @override
  VerificationContext validateIntegrity(
    Insertable<OperationEnAttente> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('genre')) {
      context.handle(
        _genreMeta,
        genre.isAcceptableOrUnknown(data['genre']!, _genreMeta),
      );
    } else if (isInserting) {
      context.missing(_genreMeta);
    }
    if (data.containsKey('contenu')) {
      context.handle(
        _contenuMeta,
        contenu.isAcceptableOrUnknown(data['contenu']!, _contenuMeta),
      );
    } else if (isInserting) {
      context.missing(_contenuMeta);
    }
    if (data.containsKey('creee_le')) {
      context.handle(
        _creeeLeMeta,
        creeeLe.isAcceptableOrUnknown(data['creee_le']!, _creeeLeMeta),
      );
    } else if (isInserting) {
      context.missing(_creeeLeMeta);
    }
    if (data.containsKey('essais')) {
      context.handle(
        _essaisMeta,
        essais.isAcceptableOrUnknown(data['essais']!, _essaisMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OperationEnAttente map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OperationEnAttente(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      genre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genre'],
      )!,
      contenu: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}contenu'],
      )!,
      creeeLe: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}creee_le'],
      )!,
      essais: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}essais'],
      )!,
    );
  }

  @override
  $OperationsEnAttenteTable createAlias(String alias) {
    return $OperationsEnAttenteTable(attachedDatabase, alias);
  }
}

class OperationEnAttente extends DataClass
    implements Insertable<OperationEnAttente> {
  final String id;
  final String genre;
  final String contenu;
  final DateTime creeeLe;
  final int essais;
  const OperationEnAttente({
    required this.id,
    required this.genre,
    required this.contenu,
    required this.creeeLe,
    required this.essais,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['genre'] = Variable<String>(genre);
    map['contenu'] = Variable<String>(contenu);
    map['creee_le'] = Variable<DateTime>(creeeLe);
    map['essais'] = Variable<int>(essais);
    return map;
  }

  OperationsEnAttenteCompanion toCompanion(bool nullToAbsent) {
    return OperationsEnAttenteCompanion(
      id: Value(id),
      genre: Value(genre),
      contenu: Value(contenu),
      creeeLe: Value(creeeLe),
      essais: Value(essais),
    );
  }

  factory OperationEnAttente.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OperationEnAttente(
      id: serializer.fromJson<String>(json['id']),
      genre: serializer.fromJson<String>(json['genre']),
      contenu: serializer.fromJson<String>(json['contenu']),
      creeeLe: serializer.fromJson<DateTime>(json['creeeLe']),
      essais: serializer.fromJson<int>(json['essais']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'genre': serializer.toJson<String>(genre),
      'contenu': serializer.toJson<String>(contenu),
      'creeeLe': serializer.toJson<DateTime>(creeeLe),
      'essais': serializer.toJson<int>(essais),
    };
  }

  OperationEnAttente copyWith({
    String? id,
    String? genre,
    String? contenu,
    DateTime? creeeLe,
    int? essais,
  }) => OperationEnAttente(
    id: id ?? this.id,
    genre: genre ?? this.genre,
    contenu: contenu ?? this.contenu,
    creeeLe: creeeLe ?? this.creeeLe,
    essais: essais ?? this.essais,
  );
  OperationEnAttente copyWithCompanion(OperationsEnAttenteCompanion data) {
    return OperationEnAttente(
      id: data.id.present ? data.id.value : this.id,
      genre: data.genre.present ? data.genre.value : this.genre,
      contenu: data.contenu.present ? data.contenu.value : this.contenu,
      creeeLe: data.creeeLe.present ? data.creeeLe.value : this.creeeLe,
      essais: data.essais.present ? data.essais.value : this.essais,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OperationEnAttente(')
          ..write('id: $id, ')
          ..write('genre: $genre, ')
          ..write('contenu: $contenu, ')
          ..write('creeeLe: $creeeLe, ')
          ..write('essais: $essais')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, genre, contenu, creeeLe, essais);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OperationEnAttente &&
          other.id == this.id &&
          other.genre == this.genre &&
          other.contenu == this.contenu &&
          other.creeeLe == this.creeeLe &&
          other.essais == this.essais);
}

class OperationsEnAttenteCompanion extends UpdateCompanion<OperationEnAttente> {
  final Value<String> id;
  final Value<String> genre;
  final Value<String> contenu;
  final Value<DateTime> creeeLe;
  final Value<int> essais;
  final Value<int> rowid;
  const OperationsEnAttenteCompanion({
    this.id = const Value.absent(),
    this.genre = const Value.absent(),
    this.contenu = const Value.absent(),
    this.creeeLe = const Value.absent(),
    this.essais = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OperationsEnAttenteCompanion.insert({
    required String id,
    required String genre,
    required String contenu,
    required DateTime creeeLe,
    this.essais = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       genre = Value(genre),
       contenu = Value(contenu),
       creeeLe = Value(creeeLe);
  static Insertable<OperationEnAttente> custom({
    Expression<String>? id,
    Expression<String>? genre,
    Expression<String>? contenu,
    Expression<DateTime>? creeeLe,
    Expression<int>? essais,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (genre != null) 'genre': genre,
      if (contenu != null) 'contenu': contenu,
      if (creeeLe != null) 'creee_le': creeeLe,
      if (essais != null) 'essais': essais,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OperationsEnAttenteCompanion copyWith({
    Value<String>? id,
    Value<String>? genre,
    Value<String>? contenu,
    Value<DateTime>? creeeLe,
    Value<int>? essais,
    Value<int>? rowid,
  }) {
    return OperationsEnAttenteCompanion(
      id: id ?? this.id,
      genre: genre ?? this.genre,
      contenu: contenu ?? this.contenu,
      creeeLe: creeeLe ?? this.creeeLe,
      essais: essais ?? this.essais,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (genre.present) {
      map['genre'] = Variable<String>(genre.value);
    }
    if (contenu.present) {
      map['contenu'] = Variable<String>(contenu.value);
    }
    if (creeeLe.present) {
      map['creee_le'] = Variable<DateTime>(creeeLe.value);
    }
    if (essais.present) {
      map['essais'] = Variable<int>(essais.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OperationsEnAttenteCompanion(')
          ..write('id: $id, ')
          ..write('genre: $genre, ')
          ..write('contenu: $contenu, ')
          ..write('creeeLe: $creeeLe, ')
          ..write('essais: $essais, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReglagesTable extends Reglages with TableInfo<$ReglagesTable, Reglage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReglagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nomMeta = const VerificationMeta('nom');
  @override
  late final GeneratedColumn<String> nom = GeneratedColumn<String>(
    'nom',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valeurMeta = const VerificationMeta('valeur');
  @override
  late final GeneratedColumn<String> valeur = GeneratedColumn<String>(
    'valeur',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [nom, valeur];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reglages';
  @override
  VerificationContext validateIntegrity(
    Insertable<Reglage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('nom')) {
      context.handle(
        _nomMeta,
        nom.isAcceptableOrUnknown(data['nom']!, _nomMeta),
      );
    } else if (isInserting) {
      context.missing(_nomMeta);
    }
    if (data.containsKey('valeur')) {
      context.handle(
        _valeurMeta,
        valeur.isAcceptableOrUnknown(data['valeur']!, _valeurMeta),
      );
    } else if (isInserting) {
      context.missing(_valeurMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {nom};
  @override
  Reglage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Reglage(
      nom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nom'],
      )!,
      valeur: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}valeur'],
      )!,
    );
  }

  @override
  $ReglagesTable createAlias(String alias) {
    return $ReglagesTable(attachedDatabase, alias);
  }
}

class Reglage extends DataClass implements Insertable<Reglage> {
  final String nom;
  final String valeur;
  const Reglage({required this.nom, required this.valeur});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['nom'] = Variable<String>(nom);
    map['valeur'] = Variable<String>(valeur);
    return map;
  }

  ReglagesCompanion toCompanion(bool nullToAbsent) {
    return ReglagesCompanion(nom: Value(nom), valeur: Value(valeur));
  }

  factory Reglage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Reglage(
      nom: serializer.fromJson<String>(json['nom']),
      valeur: serializer.fromJson<String>(json['valeur']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'nom': serializer.toJson<String>(nom),
      'valeur': serializer.toJson<String>(valeur),
    };
  }

  Reglage copyWith({String? nom, String? valeur}) =>
      Reglage(nom: nom ?? this.nom, valeur: valeur ?? this.valeur);
  Reglage copyWithCompanion(ReglagesCompanion data) {
    return Reglage(
      nom: data.nom.present ? data.nom.value : this.nom,
      valeur: data.valeur.present ? data.valeur.value : this.valeur,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Reglage(')
          ..write('nom: $nom, ')
          ..write('valeur: $valeur')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(nom, valeur);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Reglage &&
          other.nom == this.nom &&
          other.valeur == this.valeur);
}

class ReglagesCompanion extends UpdateCompanion<Reglage> {
  final Value<String> nom;
  final Value<String> valeur;
  final Value<int> rowid;
  const ReglagesCompanion({
    this.nom = const Value.absent(),
    this.valeur = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReglagesCompanion.insert({
    required String nom,
    required String valeur,
    this.rowid = const Value.absent(),
  }) : nom = Value(nom),
       valeur = Value(valeur);
  static Insertable<Reglage> custom({
    Expression<String>? nom,
    Expression<String>? valeur,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (nom != null) 'nom': nom,
      if (valeur != null) 'valeur': valeur,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReglagesCompanion copyWith({
    Value<String>? nom,
    Value<String>? valeur,
    Value<int>? rowid,
  }) {
    return ReglagesCompanion(
      nom: nom ?? this.nom,
      valeur: valeur ?? this.valeur,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (nom.present) {
      map['nom'] = Variable<String>(nom.value);
    }
    if (valeur.present) {
      map['valeur'] = Variable<String>(valeur.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReglagesCompanion(')
          ..write('nom: $nom, ')
          ..write('valeur: $valeur, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$BaseLocale extends GeneratedDatabase {
  _$BaseLocale(QueryExecutor e) : super(e);
  $BaseLocaleManager get managers => $BaseLocaleManager(this);
  late final $OperationsEnAttenteTable operationsEnAttente =
      $OperationsEnAttenteTable(this);
  late final $ReglagesTable reglages = $ReglagesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    operationsEnAttente,
    reglages,
  ];
}

typedef $$OperationsEnAttenteTableCreateCompanionBuilder =
    OperationsEnAttenteCompanion Function({
      required String id,
      required String genre,
      required String contenu,
      required DateTime creeeLe,
      Value<int> essais,
      Value<int> rowid,
    });
typedef $$OperationsEnAttenteTableUpdateCompanionBuilder =
    OperationsEnAttenteCompanion Function({
      Value<String> id,
      Value<String> genre,
      Value<String> contenu,
      Value<DateTime> creeeLe,
      Value<int> essais,
      Value<int> rowid,
    });

class $$OperationsEnAttenteTableFilterComposer
    extends Composer<_$BaseLocale, $OperationsEnAttenteTable> {
  $$OperationsEnAttenteTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contenu => $composableBuilder(
    column: $table.contenu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get creeeLe => $composableBuilder(
    column: $table.creeeLe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get essais => $composableBuilder(
    column: $table.essais,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OperationsEnAttenteTableOrderingComposer
    extends Composer<_$BaseLocale, $OperationsEnAttenteTable> {
  $$OperationsEnAttenteTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contenu => $composableBuilder(
    column: $table.contenu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get creeeLe => $composableBuilder(
    column: $table.creeeLe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get essais => $composableBuilder(
    column: $table.essais,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OperationsEnAttenteTableAnnotationComposer
    extends Composer<_$BaseLocale, $OperationsEnAttenteTable> {
  $$OperationsEnAttenteTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get genre =>
      $composableBuilder(column: $table.genre, builder: (column) => column);

  GeneratedColumn<String> get contenu =>
      $composableBuilder(column: $table.contenu, builder: (column) => column);

  GeneratedColumn<DateTime> get creeeLe =>
      $composableBuilder(column: $table.creeeLe, builder: (column) => column);

  GeneratedColumn<int> get essais =>
      $composableBuilder(column: $table.essais, builder: (column) => column);
}

class $$OperationsEnAttenteTableTableManager
    extends
        RootTableManager<
          _$BaseLocale,
          $OperationsEnAttenteTable,
          OperationEnAttente,
          $$OperationsEnAttenteTableFilterComposer,
          $$OperationsEnAttenteTableOrderingComposer,
          $$OperationsEnAttenteTableAnnotationComposer,
          $$OperationsEnAttenteTableCreateCompanionBuilder,
          $$OperationsEnAttenteTableUpdateCompanionBuilder,
          (
            OperationEnAttente,
            BaseReferences<
              _$BaseLocale,
              $OperationsEnAttenteTable,
              OperationEnAttente
            >,
          ),
          OperationEnAttente,
          PrefetchHooks Function()
        > {
  $$OperationsEnAttenteTableTableManager(
    _$BaseLocale db,
    $OperationsEnAttenteTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OperationsEnAttenteTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OperationsEnAttenteTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$OperationsEnAttenteTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> genre = const Value.absent(),
                Value<String> contenu = const Value.absent(),
                Value<DateTime> creeeLe = const Value.absent(),
                Value<int> essais = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OperationsEnAttenteCompanion(
                id: id,
                genre: genre,
                contenu: contenu,
                creeeLe: creeeLe,
                essais: essais,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String genre,
                required String contenu,
                required DateTime creeeLe,
                Value<int> essais = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OperationsEnAttenteCompanion.insert(
                id: id,
                genre: genre,
                contenu: contenu,
                creeeLe: creeeLe,
                essais: essais,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OperationsEnAttenteTable, OperationEnAttente>(
                    table,
                  ),
                  BaseReferences<
                    _$BaseLocale,
                    $OperationsEnAttenteTable,
                    OperationEnAttente
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OperationsEnAttenteTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseLocale,
      $OperationsEnAttenteTable,
      OperationEnAttente,
      $$OperationsEnAttenteTableFilterComposer,
      $$OperationsEnAttenteTableOrderingComposer,
      $$OperationsEnAttenteTableAnnotationComposer,
      $$OperationsEnAttenteTableCreateCompanionBuilder,
      $$OperationsEnAttenteTableUpdateCompanionBuilder,
      (
        OperationEnAttente,
        BaseReferences<
          _$BaseLocale,
          $OperationsEnAttenteTable,
          OperationEnAttente
        >,
      ),
      OperationEnAttente,
      PrefetchHooks Function()
    >;
typedef $$ReglagesTableCreateCompanionBuilder = ReglagesCompanion Function({
  required String nom,
  required String valeur,
  Value<int> rowid,
});
typedef $$ReglagesTableUpdateCompanionBuilder = ReglagesCompanion Function({
  Value<String> nom,
  Value<String> valeur,
  Value<int> rowid,
});

class $$ReglagesTableFilterComposer
    extends Composer<_$BaseLocale, $ReglagesTable> {
  $$ReglagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valeur => $composableBuilder(
    column: $table.valeur,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReglagesTableOrderingComposer
    extends Composer<_$BaseLocale, $ReglagesTable> {
  $$ReglagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valeur => $composableBuilder(
    column: $table.valeur,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReglagesTableAnnotationComposer
    extends Composer<_$BaseLocale, $ReglagesTable> {
  $$ReglagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get nom =>
      $composableBuilder(column: $table.nom, builder: (column) => column);

  GeneratedColumn<String> get valeur =>
      $composableBuilder(column: $table.valeur, builder: (column) => column);
}

class $$ReglagesTableTableManager
    extends
        RootTableManager<
          _$BaseLocale,
          $ReglagesTable,
          Reglage,
          $$ReglagesTableFilterComposer,
          $$ReglagesTableOrderingComposer,
          $$ReglagesTableAnnotationComposer,
          $$ReglagesTableCreateCompanionBuilder,
          $$ReglagesTableUpdateCompanionBuilder,
          (Reglage, BaseReferences<_$BaseLocale, $ReglagesTable, Reglage>),
          Reglage,
          PrefetchHooks Function()
        > {
  $$ReglagesTableTableManager(_$BaseLocale db, $ReglagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReglagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReglagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReglagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> nom = const Value.absent(),
            Value<String> valeur = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => ReglagesCompanion(nom: nom, valeur: valeur, rowid: rowid),
          createCompanionCallback:
              ({
                required String nom,
                required String valeur,
                Value<int> rowid = const Value.absent(),
              }) => ReglagesCompanion.insert(
                nom: nom,
                valeur: valeur,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReglagesTable, Reglage>(table),
                  BaseReferences<_$BaseLocale, $ReglagesTable, Reglage>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReglagesTableProcessedTableManager =
    ProcessedTableManager<
      _$BaseLocale,
      $ReglagesTable,
      Reglage,
      $$ReglagesTableFilterComposer,
      $$ReglagesTableOrderingComposer,
      $$ReglagesTableAnnotationComposer,
      $$ReglagesTableCreateCompanionBuilder,
      $$ReglagesTableUpdateCompanionBuilder,
      (Reglage, BaseReferences<_$BaseLocale, $ReglagesTable, Reglage>),
      Reglage,
      PrefetchHooks Function()
    >;

class $BaseLocaleManager {
  final _$BaseLocale _db;
  $BaseLocaleManager(this._db);
  $$OperationsEnAttenteTableTableManager get operationsEnAttente =>
      $$OperationsEnAttenteTableTableManager(_db, _db.operationsEnAttente);
  $$ReglagesTableTableManager get reglages =>
      $$ReglagesTableTableManager(_db, _db.reglages);
}
