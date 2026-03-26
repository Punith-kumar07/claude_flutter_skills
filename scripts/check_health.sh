#!/bin/bash
# Flutter Project Health Check
# Usage: ./scripts/check_health.sh
# Runs a comprehensive health check on the Flutter project.

set -e

echo "🔍 Flutter Project Health Check"
echo "================================"

# Check Flutter version
echo ""
echo "📱 Flutter Version:"
flutter --version

# Check for pubspec.yaml
if [ ! -f "pubspec.yaml" ]; then
  echo "❌ Not in a Flutter project directory (no pubspec.yaml)"
  exit 1
fi

# Run flutter pub get
echo ""
echo "📦 Getting dependencies..."
flutter pub get

# Run code generation
echo ""
echo "⚙️  Running code generation..."
if flutter pub run build_runner build --delete-conflicting-outputs 2>/dev/null; then
  echo "✅ Code generation successful"
else
  echo "⚠️  Code generation had issues (check output above)"
fi

# Run analyze
echo ""
echo "🔬 Analyzing code..."
if flutter analyze; then
  echo "✅ No analysis issues"
fi

# Run tests
echo ""
echo "🧪 Running tests..."
if flutter test --coverage 2>/dev/null; then
  echo "✅ All tests pass"
else
  echo "❌ Some tests failed"
fi

# Check outdated packages
echo ""
echo "📦 Checking for outdated packages..."
flutter pub outdated

echo ""
echo "================================"
echo "✅ Health check complete!"
