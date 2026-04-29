#! /usr/bin/bash

echo "String domainDefine = 'app.getassets-e.com/';
    //'preprod-dynamic.getassets-e.com/'" > lib/config/domain.dart

path_to_pubspec="pubspec.yaml"

# Obtén la versión actual del archivo pubspec.yaml
current_version=$(awk '/^version:/ {print $2}' "$path_to_pubspec")

# Extrae la parte de la versión sin el número de build
current_version_without_build=$(echo "$current_version" | sed 's/+.*//')

# Calcula el nuevo número de build basado en el conteo de commits de Git
gitcount=$(git log | grep "^commit" | wc -l | xargs)
new_version="$current_version_without_build+$gitcount"

# Actualiza el archivo pubspec.yaml con la nueva versión
if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS (requiere un espacio después de -i)
    sed -i '' -e "s/version: $current_version/version: $new_version/g" "$path_to_pubspec"
else
    # GNU sed (no requiere espacio después de -i)
    sed -i'' -e "s/version: $current_version/version: $new_version/g" "$path_to_pubspec"
fi

echo "Versión actualizada a $new_version"

echo "String currentVersion = '$new_version';" > lib/config/version.dart

# Ejecuta el comando de Flutter y espera a que termin
flutter build appbundle --release &&
# flutter build apk &&

# Continúa con el resto de las tareas solo si el build fue exitoso
echo "String domainDefine = 'preprod-dynamic.getassets-e.com/';
    //'app.getassets-e.com/'" > lib/config/domain.dart

git add .
git commit -m "new Feature"
