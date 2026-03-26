#!/bin/bash
# Flutter Feature Scaffolder
# Usage: ./scripts/new_feature.sh <feature_name>
# Example: ./scripts/new_feature.sh auth
# Creates the full clean architecture folder structure for a feature.

set -e

if [ -z "$1" ]; then
  echo "Usage: $0 <feature_name>"
  echo "Example: $0 auth"
  exit 1
fi

FEATURE=$1
BASE="lib/features/$FEATURE"

# Create directory structure
mkdir -p "$BASE/data/datasources"
mkdir -p "$BASE/data/models"
mkdir -p "$BASE/data/repositories"
mkdir -p "$BASE/domain/entities"
mkdir -p "$BASE/domain/repositories"
mkdir -p "$BASE/domain/usecases"
mkdir -p "$BASE/presentation/providers"
mkdir -p "$BASE/presentation/screens"
mkdir -p "$BASE/presentation/widgets"

# Create mirror test structure
mkdir -p "test/features/$FEATURE/data/datasources"
mkdir -p "test/features/$FEATURE/data/repositories"
mkdir -p "test/features/$FEATURE/domain/usecases"
mkdir -p "test/features/$FEATURE/presentation/providers"

# Scaffold placeholder files
ENTITY=$(echo "$FEATURE" | sed 's/_/ /g' | python3 -c "import sys; print(''.join(w.capitalize() for w in sys.stdin.read().split()))")

cat > "$BASE/domain/entities/${FEATURE}.dart" << EOF
class $ENTITY {
  const $ENTITY({required this.id});

  final String id;

  $ENTITY copyWith({String? id}) {
    return $ENTITY(id: id ?? this.id);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is $ENTITY && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => '${ENTITY}(id: \$id)';
}
EOF

cat > "$BASE/domain/repositories/${FEATURE}_repository.dart" << EOF
import '../entities/${FEATURE}.dart';

abstract interface class ${ENTITY}Repository {
  Future<$ENTITY> getById(String id);
  Future<List<$ENTITY>> getAll();
  Future<void> create($ENTITY entity);
  Future<void> update($ENTITY entity);
  Future<void> delete(String id);
}
EOF

cat > "$BASE/data/models/${FEATURE}_model.dart" << EOF
import 'package:json_annotation/json_annotation.dart';
import '../../domain/entities/${FEATURE}.dart';

part '${FEATURE}_model.g.dart';

@JsonSerializable()
class ${ENTITY}Model extends $ENTITY {
  const ${ENTITY}Model({required super.id});

  factory ${ENTITY}Model.fromJson(Map<String, dynamic> json) =>
      _\$${ENTITY}ModelFromJson(json);

  Map<String, dynamic> toJson() => _\$${ENTITY}ModelToJson(this);

  factory ${ENTITY}Model.fromEntity($ENTITY entity) =>
      ${ENTITY}Model(id: entity.id);
}
EOF

cat > "$BASE/presentation/providers/${FEATURE}_provider.dart" << EOF
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '${FEATURE}_provider.g.dart';

@riverpod
class ${ENTITY}Notifier extends _\$${ENTITY}Notifier {
  @override
  Future<void> build() async {
    // Initialize provider
  }
}
EOF

echo "✅ Feature '$FEATURE' scaffolded successfully!"
echo ""
echo "Created:"
echo "  $BASE/"
echo "    data/datasources/     ← Add remote/local datasources"
echo "    data/models/          ← ${FEATURE}_model.dart (edit to add fields)"
echo "    data/repositories/    ← Add repository implementation"
echo "    domain/entities/      ← ${FEATURE}.dart (edit to add fields)"
echo "    domain/repositories/  ← ${FEATURE}_repository.dart"
echo "    domain/usecases/      ← Add use cases"
echo "    presentation/providers/ ← ${FEATURE}_provider.dart"
echo "    presentation/screens/   ← Add screen widgets"
echo "    presentation/widgets/   ← Add reusable widgets"
echo ""
echo "Next steps:"
echo "  1. Add fields to lib/features/$FEATURE/domain/entities/${FEATURE}.dart"
echo "  2. Update lib/features/$FEATURE/data/models/${FEATURE}_model.dart"
echo "  3. Run: flutter pub run build_runner build --delete-conflicting-outputs"
