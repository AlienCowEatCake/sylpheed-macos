#!/bin/bash -e

SOURCE_DIR="$(cd "$(dirname "${0}")" && pwd)"
#SOURCE_DIR="${HOME}/Desktop/sylpheed-macos"
APP_CERT="Developer ID Application: Petr Zhigalov (48535TNTA7)"
NOTARIZE_USERNAME="peter.zhigalov@gmail.com"
NOTARIZE_PASSWORD="@keychain:Notarize: ${NOTARIZE_USERNAME}"
NOTARIZE_ASC_PROVIDER="${APP_CERT: -11:10}"

# @note Override HOME dir because it is too hard to override ALL paths in gtk-osx and other scripts
HOME_DEV="${PWD}/devroot"
HOME_PREV="${HOME}"
export HOME="${HOME_DEV}"
rm -rf "${HOME_DEV}"
mkdir -p "${HOME_DEV}"

export MACOSX_DEPLOYMENT_TARGET="10.10"
export PATH="${HOME}/gtk/inst/bin:${HOME}/.new_local/bin:${HOME}/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin:/Library/Apple/usr/bin:"
export PKG_CONFIG_PATH="${HOME}/gtk/inst/lib/pkgconfig:"
export CFLAGS="-O3 -Wno-int-conversion -Wno-incompatible-function-pointer-types -Wno-implicit-int"
CFLAGS_TARGET="${CFLAGS} -Werror=unguarded-availability-new"
export CPPFLAGS="-DNDEBUG"
CPPFLAGS_TARGET="${CPPFLAGS}"
export CXXFLAGS="${CFLAGS}"
CXXFLAGS_TARGET="${CFLAGS_TARGET}"
export OBJCFLAGS="${CFLAGS}"
OBJCFLAGS_TARGET="${CFLAGS_TARGET}"

function target_build_env {
    CFLAGS="${CFLAGS_TARGET}" \
    CPPFLAGS="${CPPFLAGS_TARGET}" \
    CXXFLAGS="${CXXFLAGS_TARGET}" \
    OBJCFLAGS="${OBJCFLAGS_TARGET}" \
    "${@}"
}

#git clone https://gitlab.gnome.org/GNOME/gtk-osx.git
tar -xvpf "${SOURCE_DIR}/sources/gtk-osx.git.tar.bz2"
cd gtk-osx
git checkout e9fc8c35ea404420d5bf700e835f7d48d2d38ac2
# @note Lock Rust version because 10.7-10.11 support is dropped since 1.74.0
sed -i '' 's|\(.*sh\.rustup\.rs.*--profile minimal\)|\1 --default-toolchain 1.73.0|' ./gtk-osx-setup.sh
# @note Lock some Python packages to avoid error "ImportError: cannot import name 'LegacySpecifier' from 'packaging.specifiers'"
sed -i '' 's|\($PIPENV install\)|\1 "packaging<21.3" "setuptools<69.5"|' ./gtk-osx-setup.sh
# @note Update Ninja version
sed -i '' 's|\(ninja/releases/download/\)v1\.10\.2|\1v1.13.2|' ./gtk-osx-setup.sh
# @note Skip Rust installation because it is not required for all packages
sed -i '' 's|\(if test -x "$RUSTUP"\)|if true; then echo "Rust installation was skipped"; el\1|' ./gtk-osx-setup.sh
# @note Enable error handling
sed -i '' 's|\(#!/usr/bin/env bash\)|\1 -e -x|' ./gtk-osx-setup.sh
sed -i '' 's/\(.*=`which [^`]*`\)/\1 || true/g' ./gtk-osx-setup.sh
# @note Add retry on curl error
sed -i '' 's|\(curl \)|\1--retry 5 --fail |g' ./gtk-osx-setup.sh
# @note Use system python3
sed -i '' 's|\(if test ! -x "$PYENV\)|if true; then echo "Pyenv installation was skipped"; el\1|' ./gtk-osx-setup.sh
sed -i '' 's|\(export PYENV_VERSION=\)\($PYTHON_VERSION\)|#\1\2\n\1"$(python3 --version \| sed "s/[^0-9\.]//g")"|' ./gtk-osx-setup.sh
sed -i '' 's|\($PYENV install -v $PYENV_VERSION\)|#\1|' ./gtk-osx-setup.sh
sed -i '' 's|\(PIP="$PYENV_ROOT/shims/pip3"\)|#\1\nPIP="python3 -m pip"|' ./gtk-osx-setup.sh
sed -i '' 's|\($PIP install --upgrade --user pipenv==\)2020\.11\.15|\12021.11.9|' ./gtk-osx-setup.sh
sed -i '' 's|\(\[\[source\]\]\)|\1\nname = "pypi"|' ./gtk-osx-setup.sh
# @note Fix builds in isolated networks
sed -i '' "s|\([ \t]*\)\(curl .*\$BASEURL/\)\([^ ]*\)\([ \t]*-o[ \t]*\)\(.*\)|\1#\2\3\4\5\n\1cp -a \"${SOURCE_DIR}/sources/jhbuildrc/\3\" \5|" ./gtk-osx-setup.sh
sed -i '' "s|\(\$PIP install\)|\1 --no-index --find-links \"${SOURCE_DIR}/sources/pip\"|" ./gtk-osx-setup.sh
sed -i '' "s|\(\$PIPENV install\)|\$PIP install --no-index --find-links \"${SOURCE_DIR}/sources/pip\" meson\n#\1|" ./gtk-osx-setup.sh
sed -i '' 's|\(pygments = \)|# \1|' ./gtk-osx-setup.sh
sed -i '' 's|\(meson = \)|# \1|' ./gtk-osx-setup.sh
sed -i '' 's|\(docutils = \)|# \1|' ./gtk-osx-setup.sh
sed -i '' 's|\(gi-docgen = \)|# \1|' ./gtk-osx-setup.sh
sed -i '' 's|\(git pull\)|#\1|' ./gtk-osx-setup.sh
sed -i '' 's|\(git reset\)|# \1|' ./gtk-osx-setup.sh
cd ..

#git clone https://gitlab.gnome.org/GNOME/gtk-mac-bundler.git
tar -xvpf "${SOURCE_DIR}/sources/gtk-mac-bundler.git.tar.bz2"
cd gtk-mac-bundler
git checkout b01203ec8073637e0c0909f598eded9a260d19cd
cd ..

#curl --retry 5 --fail -LO https://sylpheed.sraoss.jp/sylpheed/v3.8beta/sylpheed-3.8.0beta1.tar.xz
cp -a "${SOURCE_DIR}/sources/sylpheed-3.8.0beta1.tar.xz" ./
#curl --retry 5 --fail -Lo qdbm-1.8.78.tar.gz https://snapshot.debian.org/archive/debian/20111016T212433Z/pool/main/q/qdbm/qdbm_1.8.78.orig.tar.gz
cp -a "${SOURCE_DIR}/sources/qdbm-1.8.78.tar.gz" ./
#curl --retry 5 --fail -LO http://sylpheed.sraoss.jp/sylfilter/src/sylfilter-0.8.tar.gz
cp -a "${SOURCE_DIR}/sources/sylfilter-0.8.tar.gz" ./

for ARCH in arm64 x86_64 ; do
    # @note Workaround for SIP workaround in gtk-osx
    mkdir -p "${HOME}/.new_local/bin"
    rm -rf "${HOME}/.new_local/bin/bash"
    cat << EOF > "${HOME}/.new_local/bin/bash"
#!/bin/bash -e
/bin/bash "\${@}"
EOF
    chmod 755 "${HOME}/.new_local/bin/bash"

    unzip -d "${HOME}/.new_local/bin" "${SOURCE_DIR}/sources/ninja-mac.zip"

    mkdir -p "${HOME}/Source"
    pushd "${HOME}/Source" >/dev/null
    tar -xvpf "${SOURCE_DIR}/sources/jhbuild.git.tar.bz2"
    popd >/dev/null

    mkdir -p "${HOME}/gtk/source/pkgs"
    cp -a "${SOURCE_DIR}/sources/pkgs/"* "${HOME}/gtk/source/pkgs"

    cd gtk-osx
    arch -${ARCH} ./gtk-osx-setup.sh
    cd ..

    cd gtk-mac-bundler
    arch -${ARCH} make install
    cd ..

    pushd "${HOME}/Source/jhbuild" >/dev/null
    git checkout c23ed55f46054b505389c5b6c261c335328cdd5d
    git cherry-pick --no-commit 13b481dfd98298f0cca8f1117999d68bf17eb7cd
    git cherry-pick --no-commit 6bab6297f0a58ada484b99c9303c6092266dd898
    git cherry-pick --no-commit 1fd39a82717816562dbcf16d8284a56f1d45dfcb
    popd >/dev/null

    mkdir -p "${HOME}/gtk/inst/lib/pkgconfig"
    cat << EOF > "${HOME}/gtk/inst/lib/pkgconfig/zlib.pc"
Name: zlib
Description: zlib compression library
Version: 1.4

Requires:
Libs: -lz
Cflags:
EOF

    mkdir -p "${HOME}/gtk/inst/lib/pkgconfig" "${HOME}/gtk/inst/include/enchant-2"
    cp -a "${SOURCE_DIR}/enchant/enchant.h" "${HOME}/gtk/inst/include/enchant-2/"
    clang "${SOURCE_DIR}/enchant/enchant.m" ${CPPFLAGS_TARGET} ${OBJCFLAGS_TARGET} -Wall -Wextra \
        -dynamiclib -fPIC -current_version 11.22.0 -compatibility_version 11.0.0 \
        -mmacos-version-min=${MACOSX_DEPLOYMENT_TARGET} -arch ${ARCH} -framework AppKit -framework Foundation \
        -o "${HOME}/gtk/inst/lib/libenchant-2.dylib" -install_name "${HOME}/gtk/inst/lib/libenchant-2.dylib"
    cat << EOF > "${HOME}/gtk/inst/lib/pkgconfig/enchant-2.pc"
prefix=${HOME}/gtk/inst
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include

Name: libenchant
Description: A spell checking library
Version: 2.8.22
Libs: -L\${libdir} -lenchant-2
Cflags: -I\${includedir}/enchant-2
EOF

    cat << EOF > "${HOME}/.config/jhbuildrc-custom"
use_local_modulesets = True
modulesets_dir = '${SOURCE_DIR}/modulesets'
setup_sdk(target="${MACOSX_DEPLOYMENT_TARGET}", architectures=["${ARCH}"])
setup_release()
EOF

    target_build_env arch -${ARCH} jhbuild bootstrap

    tar -xvpf sylpheed-3.8.0beta1.tar.xz
    cd sylpheed-3.8.0beta1
    find "${SOURCE_DIR}/patches/sylpheed" -name '*.patch' | sort | while IFS= read -r item ; do patch -p1 -i "${item}" ; done
    target_build_env arch -${ARCH} jhbuild run \
        ./makeosx.sh --disable-dependency-tracking --enable-oniguruma --build=${ARCH/arm64/aarch64}-apple-darwin
    cd ..

    tar -xvpf qdbm-1.8.78.tar.gz
    cd qdbm-1.8.78
    target_build_env arch -${ARCH} jhbuild run \
        ./configure --prefix="${HOME}/gtk/inst" --enable-stable --enable-pthread --enable-zlib --enable-iconv
    for i in $(cat Makefile.in | grep -E '^MYLIBOBJS = ' | sed 's|MYLIBOBJS = || ; s|\.o||g') ; do
        target_build_env arch -${ARCH} jhbuild run \
            clang ${CPPFLAGS_TARGET} ${CFLAGS_TARGET} \
                -mmacos-version-min=${MACOSX_DEPLOYMENT_TARGET} -arch ${ARCH} \
                -DQDBM_STATIC -DMYPTHREAD -DMYZLIB -DMYICONV -fPIC -I. \
                -c "${i}.c" -o "${i}.o"
    done
    target_build_env arch -${ARCH} jhbuild run \
        ar rcs "${HOME}/gtk/inst/lib/libqdbm.a" *.o
    for i in $(cat Makefile.in | grep -E '^MYHEADS = ' | sed 's|MYHEADS = ||') ; do
        cp -a "${i}" "${HOME}/gtk/inst/include/"
    done
    cat << EOF > "${HOME}/gtk/inst/lib/pkgconfig/qdbm.pc"
Name: QDBM
Description: a high performance embedded database library
Version: 1.8.78
Libs: -L${HOME}/gtk/inst/lib ${HOME}/gtk/inst/lib/libqdbm.a -lz -lpthread -liconv
Cflags: -I${HOME}/gtk/inst/include -DQDBM_STATIC
EOF
    cd ..

    tar -xvpf sylfilter-0.8.tar.gz
    cd sylfilter-0.8
    find "${SOURCE_DIR}/patches/sylfilter" -name '*.patch' | sort | while IFS= read -r item ; do patch -p1 -i "${item}" ; done
    target_build_env arch -${ARCH} jhbuild run \
        ./configure --prefix="${HOME}/gtk/inst" --disable-dependency-tracking --enable-shared --disable-static \
            --enable-sqlite --enable-qdbm --disable-gdbm --with-libsylph=sylpheed --with-pic
    target_build_env arch -${ARCH} jhbuild run \
        clang ${CPPFLAGS_TARGET} ${CFLAGS_TARGET} \
                -mmacos-version-min=${MACOSX_DEPLOYMENT_TARGET} -arch ${ARCH} \
                lib/*.c lib/filters/*.c src/*.c \
                -I. -I./lib -I./lib/filters -I${HOME}/gtk/inst/include/sylpheed -lsylph-0 \
                $(pkg-config --cflags glib-2.0 qdbm sqlite3) $(pkg-config --libs glib-2.0 qdbm sqlite3) \
                -o "${HOME}/gtk/inst/bin/sylfilter"
    arch -${ARCH} strip "${HOME}/gtk/inst/bin/sylfilter"
    cd ..

    cd sylpheed-3.8.0beta1
    cd macosx/bundle
    sed -i '' 's|\(</main-binary>\)|\1\n  <binary>${prefix}/bin/sylfilter</binary>|' sylpheed.bundle
    arch -${ARCH} jhbuild run gtk-mac-bundler sylpheed.bundle
    mv "${HOME}/Desktop/Sylpheed.app/Contents/Resources/bin/sylfilter" "${HOME}/Desktop/Sylpheed.app/Contents/MacOS/"
    mv "${HOME}/Desktop/Sylpheed.app/Contents/Resources/bin/syl-auth-helper" "${HOME}/Desktop/Sylpheed.app/Contents/MacOS/"
    if [ ! "$(ls -A "${HOME}/Desktop/Sylpheed.app/Contents/Resources/bin")" ] ; then
        rm -rf "${HOME}/Desktop/Sylpheed.app/Contents/Resources/bin"
    fi
    cd ../..
    for i in en $(find po -name '*.po' | sed 's|.*/|| ; s|\..*|| ; s|@.*||' | sort | uniq)
    do
        mkdir -p "${HOME}/Desktop/Sylpheed.app/Contents/Resources/${i}.lproj"
    done
    cd ..
    mv "${HOME}/Desktop/Sylpheed.app" "${HOME}/Desktop/Sylpheed_${ARCH}.app"

    rm -rf \
        "${HOME}/.cache/g-ir-scanner" \
        "${HOME}/.cache/jhbuild" \
        "${HOME}/.local" \
        "${HOME}/.new_local" \
        "${HOME}/gtk" \
        "${HOME}/Source" \
        "qdbm-1.8.78" \
        "sylfilter-0.8" \
        "sylpheed-3.8.0beta1"
done

mv "${HOME}/Desktop/Sylpheed_x86_64.app" "${HOME}/Desktop/Sylpheed.app"

BUNDLE_EXECUTABLE="$(plutil -extract CFBundleExecutable xml1 -o - "${HOME}/Desktop/Sylpheed.app/Contents/Info.plist" | sed -n 's|.*<string>\(.*\)<\/string>.*|\1|p')"
find "${HOME}/Desktop/Sylpheed.app/Contents/Resources/lib" -type f \( -name '*.so' -or -name '*.dylib' \) -print0 | while IFS= read -r -d '' item
do
    lipo "${item}" "$(echo "${item}" | sed "s|^${HOME}/Desktop/Sylpheed.app|${HOME}/Desktop/Sylpheed_arm64.app|")"  -create -output "${item##*/}"
    mv "${item##*/}" "${item}"
    chmod 755 "${item}"
done
find "${HOME}/Desktop/Sylpheed.app/Contents/MacOS" -type f -print0 | while IFS= read -r -d '' item
do
    if [ "${item##*/}_" != "${BUNDLE_EXECUTABLE}_" ]; then
        lipo "${item}" "$(echo "${item}" | sed "s|^${HOME}/Desktop/Sylpheed.app|${HOME}/Desktop/Sylpheed_arm64.app|")"  -create -output "${item##*/}"
        mv "${item##*/}" "${item}"
        chmod 755 "${item}"
    fi
done

echo 'gtk-theme-name = "Clearlooks"' >> "${HOME}/Desktop/Sylpheed.app/Contents/Resources/etc/gtk-2.0/gtkrc"
clang "${SOURCE_DIR}/launcher/launcher.m" \
    -mmacos-version-min=${MACOSX_DEPLOYMENT_TARGET} -arch x86_64 -arch arm64 \
    ${CPPFLAGS_TARGET} ${OBJCFLAGS_TARGET} -Wall -Wextra -framework Foundation \
    -o "${HOME}/Desktop/Sylpheed.app/Contents/MacOS/${BUNDLE_EXECUTABLE}"
cp "${SOURCE_DIR}/misc/sylpheed.icns" "${HOME}/Desktop/Sylpheed.app/Contents/Resources/sylpheed.icns"
base64 -d -i "${SOURCE_DIR}/misc/oauth2.ini.b64" -o "${HOME}/Desktop/Sylpheed.app/Contents/Resources/oauth2.ini"
plutil -replace LSMinimumSystemVersion -string "${MACOSX_DEPLOYMENT_TARGET}" "${HOME}/Desktop/Sylpheed.app/Contents/Info.plist"
plutil -replace LSArchitecturePriority -json '["arm64","x86_64"]' "${HOME}/Desktop/Sylpheed.app/Contents/Info.plist"

BUNDLE_IDENTIFIER="$(plutil -extract CFBundleIdentifier xml1 -o - "${HOME}/Desktop/Sylpheed.app/Contents/Info.plist" | sed -n 's|.*<string>\(.*\)<\/string>.*|\1|p')"
#BUNDLE_VERSION="$(plutil -extract CFBundleVersion xml1 -o - "${HOME}/Desktop/Sylpheed.app/Contents/Info.plist" | sed -n 's|.*<string>\(.*\)<\/string>.*|\1|p')"
BUNDLE_VERSION="$(plutil -extract CFBundleGetInfoString xml1 -o - "${HOME}/Desktop/Sylpheed.app/Contents/Info.plist" | sed -n 's|.*<string>\(.*\)<\/string>.*|\1|p' | sed 's|[, ].*||')"
INSTALL_DIR="${PWD}/Sylpheed"
rm -rf "${INSTALL_DIR}"
mkdir -p "${INSTALL_DIR}"
ditto --norsrc --noextattr --noqtn "${HOME}/Desktop/Sylpheed.app" "${INSTALL_DIR}/Sylpheed.app"
ln -s "/Applications" "${INSTALL_DIR}/Applications"

rm -rf \
    "gtk-osx" \
    "gtk-mac-bundler" \
    "qdbm-1.8.78.tar.gz" \
    "sylfilter-0.8.tar.gz" \
    "sylpheed-3.8.0beta1.tar.xz" \
    "${HOME}/.config/jhbuildrc" \
    "${HOME}/.config/jhbuildrc-custom" \
    "${HOME}/.config/pip" \
    "${HOME}/.rustup" \
    "${HOME}/Desktop/Sylpheed*.app" \
    "${HOME_DEV}"

# @note Restore HOME dir because it is required for signing
export HOME="${HOME_PREV}"

function sign() {
    local APP_CERT="${APP_CERT}"
    if [ ! -z "${ADHOC_SIGN+x}" ] ; then
        APP_CERT='-'
    fi
    local max_retry=10
    local last_retry=$((${max_retry}-1))
    for ((i=0; i<${max_retry}; i++)) ; do
        if arch -x86_64 /usr/bin/codesign \
                --sign "${APP_CERT}" \
                --deep \
                --force \
                --timestamp \
                --options runtime \
                --entitlements "${SOURCE_DIR}/entitlements/entitlements.entitlements" \
                --verbose \
                --strict \
                "${1}" ; then
            if [ ${i} != 0 ] ; then
                echo "Sign completed at ${i} retry"
            fi
            break
        else
            if [ ${i} != ${last_retry} ] ; then
                echo "Signing failed, retry ..."
                sleep 5
            else
                exit 2
            fi
        fi
    done
}
function notarize() {
    if [ -z "${ADHOC_SIGN+x}" ] ; then
        /usr/bin/python3 -B -u "${SOURCE_DIR}/scripts/MacNotarizer.py" \
            --application "${1}" \
            --primary-bundle-id "${2}" \
            --username "${NOTARIZE_USERNAME}" \
            --password "${NOTARIZE_PASSWORD}" \
            --asc-provider "${NOTARIZE_ASC_PROVIDER}"
    fi
}
find "${INSTALL_DIR}/Sylpheed.app/Contents/Resources/lib" \( -name '*.so' -or -name '*.dylib' \) -print0 | while IFS= read -r -d '' item ; do sign "${item}" ; done
find "${INSTALL_DIR}/Sylpheed.app/Contents/MacOS" -type f -print0 | while IFS= read -r -d '' item ; do sign "${item}" ; done
sign "${INSTALL_DIR}/Sylpheed.app"
notarize "${INSTALL_DIR}/Sylpheed.app" "${BUNDLE_IDENTIFIER}"

pushd "${INSTALL_DIR}" >/dev/null
cp "${SOURCE_DIR}/misc/README.rtf" ./
/usr/bin/python3 -B -u "${SOURCE_DIR}/scripts/DMGCustomizer.py"
popd >/dev/null

hdiutil create -format UDBZ -fs HFS+ -srcfolder "Sylpheed" -volname "Sylpheed" "Sylpheed_${BUNDLE_VERSION}.dmg"
sign "Sylpheed_${BUNDLE_VERSION}.dmg"
notarize "Sylpheed_${BUNDLE_VERSION}.dmg" "${BUNDLE_IDENTIFIER}"

rm -rf "${INSTALL_DIR}"
echo "DONE"
