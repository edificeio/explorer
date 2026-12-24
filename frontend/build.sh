#!/bin/bash

# Options
NO_DOCKER=""
for i in "$@"
do
case $i in
  --no-docker*)
  NO_DOCKER="true"
  shift
  ;;
  *)
  ;;
esac
done

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <clean|init|localDep|build|install|watch>"
  echo "Example: $0 clean"
  echo "Example: $0 init"
  echo "Example: $0 localDep   Use this option to update the edifice-ts-client NPM dependency with a local version"
  echo "Example: $0 build"
  echo "Example: $0 install"
  echo "Example: $0 [--springboard=recette] watch"
  exit 1
fi

if [ ! -e node_modules ]
then
  mkdir node_modules
fi

if [ -z ${USER_UID:+x} ]
then
  export USER_UID=1000
  export GROUP_GID=1000
fi

# options
SPRINGBOARD="recette"
for i in "$@"
do
case $i in
    -s=*|--springboard=*)
    SPRINGBOARD="${i#*=}"
    shift
    ;;
    *)
    ;;
esac
done

clean () {
  rm -rf node_modules dist build .gradle .pnpm-store
  rm -f pnpm-lock.yaml
}

init() {
  if [ "$NO_DOCKER" = "true" ] ; then
    pnpm install
  else
    docker-compose run --rm -u "$USER_UID:$GROUP_GID" node sh -c "pnpm install"
  fi
}

# Install local dependencies as tarball (installing as folder creates symlinks which won't resolve in the docker container)
localDep () {
  if [ -e $PWD/../edifice-ts-client ]; then
    rm -rf edifice-ts-client.tar edifice-ts-client.tar.gz
    mkdir edifice-ts-client.tar && mkdir edifice-ts-client.tar/dist \
      && cp -R $PWD/../edifice-ts-client/dist $PWD/../edifice-ts-client/package.json edifice-ts-client.tar
    tar cfzh edifice-ts-client.tar.gz edifice-ts-client.tar
    docker-compose run --rm -u "$USER_UID:$GROUP_GID" node sh -c "pnpm install --no-save edifice-ts-client.tar.gz"
    rm -rf edifice-ts-client.tar edifice-ts-client.tar.gz
  fi
}

build () {
  if [ "$NO_DOCKER" = "true" ] ; then
    pnpm build
  else
    docker-compose run --rm -u "$USER_UID:$GROUP_GID" node sh -c "pnpm build"
  fi
  status=$?
  if [ $status != 0 ];
  then
    exit $status
  fi
}

linkDependencies () {
  # Check if the edifice-frontend-framework directory exists
  if [ ! -d "$PWD/../../edifice-frontend-framework/packages" ]; then
    echo "Directory edifice-frontend-framework/packages does not exist."
    exit 1
  else
    echo "Directory edifice-frontend-framework/packages exists."
  fi


  # # Extract dependencies from package.json using sed
  DEPENDENCIES=$(sed -n '/"dependencies": {/,/}/p' package.json | sed -n 's/ *"@edifice\.io\/\([^"]*\)":.*/\1/p')
  DEPENDENCIES="$DEPENDENCIES $(sed -n '/"peerDependencies": {/,/}/p' package.json | sed -n 's/ *"@edifice\.io\/\([^"]*\)":.*/\1/p')"

  # # Link each dependency if it exists in the edifice-frontend-framework
  for dep in $DEPENDENCIES; do
    # Handle special case for ts-client
    package_path="$PWD/../../edifice-frontend-framework/packages/$dep"

    if [ -d "$package_path" ]; then
      echo "Linking package: $dep"
      (cd "$package_path" && pnpm link --global)
    else
      echo "Package $dep not found in edifice-frontend-framework."
    fi
  done

  # # Link the packages in the current application
  echo "Linking packages in the current application..."
  Link each dependency from package.json
  for dep in $DEPENDENCIES; do
    pnpm link --global "@edifice.io/$dep"
  done

  echo "All specified packages have been linked successfully."
}

cleanDependencies() {
  rm -rf node_modules && rm -f pnpm-lock.yaml && pnpm install
}

publishNPM () {
  echo "[publish] Publish package..."
  LOCAL_BRANCH=$(echo $GIT_BRANCH | sed -e "s|origin/||g")
  TIMESTAMP=$(date +%Y%m%d%H%M%S)
  LATEST_TAG=$(git describe --tags --abbrev=0 2>/dev/null || echo "1.0.0")
  LATEST_TAG=${LATEST_TAG#v}

  if [ "$LOCAL_BRANCH" = "main" ]; then
    TAG_BRANCH="latest"
    NEW_VERSION="$LATEST_TAG"
  else
    TAG_BRANCH="$LOCAL_BRANCH"
    NEW_VERSION="$LATEST_TAG-$LOCAL_BRANCH.$TIMESTAMP"
    echo "[publish] Update version with the exact version"
    docker compose run -e NPM_TOKEN=$NPM_PUBLIC_TOKEN --rm -u "$USER_UID:$GROUP_GID" node sh -c "pnpm exec npm version $NEW_VERSION --no-git-tag-version"
  fi

  docker compose run -e NPM_TOKEN=$NPM_PUBLIC_TOKEN --rm -u "$USER_UID:$GROUP_GID" node sh -c "pnpm publish --no-git-checks --access public --tag $TAG_BRANCH"
}

# Publication of the build on Nexus, under the new @edifice.io name
# (ENABLING-1454). Sets the exact version in package.json itself, as publishNPM
# does (same rule: main keeps its version, other branches get a timestamped
# prerelease of the latest git tag). The Jenkinsfile puts the Nexus .npmrc in
# place and copies the nexus-rename.js managed file as nexus-rename.cjs; it
# rewrites the name and keeps the original in package.json.npmjs. The @edifice.io peer dependencies keep their
# names on Nexus: no alias needed.
publishNexusNpm () {
  echo "[publishNexusNpm] Publish package on Nexus..."
  LOCAL_BRANCH=$(echo $GIT_BRANCH | sed -e "s|origin/||g")
  if [ "$LOCAL_BRANCH" = "main" ]; then
    TAG_BRANCH="latest"
  else
    TAG_BRANCH="$LOCAL_BRANCH"
    TIMESTAMP=$(date +%Y%m%d%H%M%S)
    LATEST_TAG=$(git describe --tags --abbrev=0 2>/dev/null || echo "1.0.0")
    LATEST_TAG=${LATEST_TAG#v}
    NEW_VERSION="$LATEST_TAG-$LOCAL_BRANCH.$TIMESTAMP"
    echo "[publishNexusNpm] Update version with the exact version"
    docker compose run -e NPM_TOKEN --rm -u "$USER_UID:$GROUP_GID" node sh -c "pnpm exec npm version $NEW_VERSION --no-git-tag-version" || return 1
  fi

  docker compose run --rm -u "$USER_UID:$GROUP_GID" node sh -c "node nexus-rename.cjs" || return 1
  docker compose run -e NPM_TOKEN --rm -u "$USER_UID:$GROUP_GID" node sh -c "pnpm publish --no-git-checks --ignore-scripts --tag $TAG_BRANCH"
  local status=$?
  # Always give the workspace its npmjs package.json back
  docker compose run --rm -u "$USER_UID:$GROUP_GID" node sh -c "node nexus-rename.cjs --restore"
  return $status
}

publishMavenLocal (){
  mvn install:install-file \
    --batch-mode \
    -DgroupId=$MVN_MOD_GROUPID \
    -DartifactId=$MVN_MOD_NAME \
    -Dversion=$MVN_MOD_VERSION \
    -Dpackaging=tar.gz \
    -Dfile=${MVN_MOD_NAME}.tar.gz
}

for param in "$@"
do
  case $param in
    clean)
      clean
      ;;
    init)
      init
      ;;
    localDep)
      localDep
      ;;
    build)
      build
      ;;
    install)
      build && archive && publishMavenLocal && rm -rf build
      ;;
    linkDependencies)
      linkDependencies
      ;;
    cleanDependencies)
      cleanDependencies
      ;;
    watch)
      watch
      ;;
    archive)
      archive
      ;;
    publishNPM)
      publishNPM
      ;;
    publishNexusNpm)
      publishNexusNpm
      ;;
    *)
      echo "Invalid argument : $param"
  esac
  if [ ! $? -eq 0 ]; then
    exit 1
  fi
done