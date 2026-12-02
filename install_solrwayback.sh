#!/usr/bin/env bash

# Downloads and installs SolrWayback, Java 11, Apache Tomcat 9, Apache Solr 9,
# and Google Chrome on Ubuntu.

set -Eeuo pipefail

DEFAULT_SOLRWAYBACK_VERSION="5.4.2"
DEFAULT_GITHUB_BASE_URL="https://github.com/netarchivesuite/solrwayback/releases/download"
DEFAULT_INSTALL_DIR="/opt"
DEFAULT_JAVA_HOME="/opt/java/jdk-11"
DEFAULT_USER_HOME="/opt/user/home"
DEFAULT_TOMCAT_VERSION="9.0.119"
DEFAULT_SOLR_VERSION="9.10.1"
LOG_FILE="/var/log/install-solrwayback-with-requirements.log"

INSTALL_DIR="${INSTALL_DIR:-$DEFAULT_INSTALL_DIR}"
SOLRWAYBACK_VERSION="${SOLRWAYBACK_VERSION:-$DEFAULT_SOLRWAYBACK_VERSION}"
SOLRWAYBACK_GITHUB_BASE_URL="${SOLRWAYBACK_GITHUB_BASE_URL:-$DEFAULT_GITHUB_BASE_URL}"
SOLRWAYBACK_USER_HOME="${SOLRWAYBACK_USER_HOME:-$DEFAULT_USER_HOME}"
TOMCAT_VERSION="${TOMCAT_VERSION:-$DEFAULT_TOMCAT_VERSION}"
TOMCAT_INSTALL_DIR="${TOMCAT_INSTALL_DIR:-$INSTALL_DIR/tomcat9}"
SOLR_VERSION="${SOLR_VERSION:-$DEFAULT_SOLR_VERSION}"
SOLR_INSTALL_DIR="${SOLR_INSTALL_DIR:-$INSTALL_DIR/solr9}"
JAVA_HOME="${JAVA_HOME:-$DEFAULT_JAVA_HOME}"

TEMP_DIR="$INSTALL_DIR/Temp"

mkdir -p "$(dirname "$LOG_FILE")"

write_log() {
    local message="$1"
    local line
    line="$(date --iso-8601=seconds): $message"
    printf '%s\n' "$line" | tee -a "$LOG_FILE"
}

fail() {
    write_log "ERROR: $1"
    exit 1
}

cleanup() {
    if [[ -d "$TEMP_DIR" ]]; then
        rm -rf -- "$TEMP_DIR"
        write_log "Removed temporary download directory $TEMP_DIR"
    fi
}

trap 'fail "Unexpected error on line $LINENO"' ERR
trap cleanup EXIT

if [[ "$(id -u)" -ne 0 ]]; then
    fail "Please run this script as root or with sudo."
fi

write_log "Checking whether required tools are available"
apt-get update
apt-get install -y curl tar unzip dpkg
for tool in curl tar unzip apt-get dpkg; do
    command -v "$tool" >/dev/null 2>&1 ||
        fail "Required tool is not available after installation: $tool"
done
write_log "Required tools are available"

mkdir -p "$INSTALL_DIR" "$TEMP_DIR"

# Install Java 11
write_log "---- Starting Java 11 installation"

if [[ -x "$JAVA_HOME/bin/java" ]]; then
    write_log "Java 11 already present at $JAVA_HOME"
else
    java_archive="$TEMP_DIR/temurin11.tar.gz"
    java_url="https://api.adoptium.net/v3/binary/latest/11/ga/linux/x64/jdk/hotspot/normal/eclipse"

    write_log "Java 11 not detected; downloading Java 11 from $java_url"
    curl -fL --retry 3 --output "$java_archive" "$java_url" ||
        fail "Java 11 download failed"

    rm -rf -- "$JAVA_HOME"
    mkdir -p "$JAVA_HOME"
    write_log "Installing Java 11 to $JAVA_HOME"
    tar -xzf "$java_archive" --strip-components=1 -C "$JAVA_HOME" ||
        fail "Java 11 extraction failed"
fi

export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

grep -q '^JAVA_HOME=' /etc/environment 2>/dev/null &&
    sed -i "s|^JAVA_HOME=.*|JAVA_HOME=\"$JAVA_HOME\"|" /etc/environment ||
    printf 'JAVA_HOME="%s"\n' "$JAVA_HOME" >> /etc/environment

cat > /etc/profile.d/solrwayback.sh <<EOF
export JAVA_HOME="$JAVA_HOME"
export PATH="\$JAVA_HOME/bin:\$PATH"
EOF

write_log "Configured system JAVA_HOME as $JAVA_HOME"

# Install SolrWayback
write_log "---- Starting SolrWayback installation"

if [[ "$SOLRWAYBACK_VERSION" == v* ]]; then
    version_token="${SOLRWAYBACK_VERSION#v}"
else
    version_token="$SOLRWAYBACK_VERSION"
fi

versioned_package_name="solrwayback_package_$version_token"
asset_name="$versioned_package_name.zip"
download_url="$SOLRWAYBACK_GITHUB_BASE_URL/$version_token/$asset_name"
zip_path="$TEMP_DIR/$asset_name"
solrwayback_install_dir="$INSTALL_DIR/solrwayback"

write_log "Install SolrWayback (version: $SOLRWAYBACK_VERSION)"
write_log "Version: $version_token"
write_log "Download URL: $download_url"
write_log "SolrWayback Install dir: $solrwayback_install_dir"
write_log "User home: $SOLRWAYBACK_USER_HOME"

mkdir -p "$solrwayback_install_dir" "$SOLRWAYBACK_USER_HOME"

write_log "Downloading SolrWayback bundle"
curl -fL --retry 3 --output "$zip_path" "$download_url" ||
    fail "SolrWayback download failed"

write_log "Extracting SolrWayback bundle to $solrwayback_install_dir"
rm -rf -- "$solrwayback_install_dir"
mkdir -p "$solrwayback_install_dir"
unzip -oq "$zip_path" -d "$solrwayback_install_dir" ||
    fail "SolrWayback extraction failed"

package_location="$solrwayback_install_dir/$versioned_package_name"
properties_path="$package_location/properties"

for file_name in solrwayback.properties solrwaybackweb.properties; do
    source_file="$properties_path/$file_name"
    [[ -f "$source_file" ]] ||
        fail "Required properties file not found: $source_file"
    cp -f -- "$source_file" "$SOLRWAYBACK_USER_HOME/"
    write_log "Copied $file_name to $SOLRWAYBACK_USER_HOME"
done

write_log "SolrWayback $SOLRWAYBACK_VERSION installed to $solrwayback_install_dir"

# Install Tomcat 9
write_log "---- Starting Apache Tomcat installation"

tomcat_archive_name="apache-tomcat-$TOMCAT_VERSION.zip"
tomcat_archive_url="https://archive.apache.org/dist/tomcat/tomcat-9/v$TOMCAT_VERSION/bin/$tomcat_archive_name"
tomcat_zip_path="$TEMP_DIR/$tomcat_archive_name"

write_log "Install Apache Tomcat (version: $TOMCAT_VERSION)"
write_log "Download URL: $tomcat_archive_url"
curl -fL --retry 3 --output "$tomcat_zip_path" "$tomcat_archive_url" ||
    fail "Tomcat archive download failed"

[[ -f "$tomcat_zip_path" ]] ||
    fail "Tomcat archive download failed: $tomcat_zip_path"

rm -rf -- "$TOMCAT_INSTALL_DIR"
mkdir -p "$TEMP_DIR/tomcat"
unzip -oq "$tomcat_zip_path" -d "$TEMP_DIR/tomcat" ||
    fail "Tomcat extraction failed"
mv -- "$TEMP_DIR/tomcat/apache-tomcat-$TOMCAT_VERSION" "$TOMCAT_INSTALL_DIR"

write_log "Tomcat 9 installed to $TOMCAT_INSTALL_DIR"

# Install Solr 9
write_log "---- Starting Apache Solr installation"

solr_archive_name="solr-$SOLR_VERSION-src.tgz"
solr_archive_url="https://archive.apache.org/dist/solr/solr/$SOLR_VERSION/$solr_archive_name"
solr_zip_path="$TEMP_DIR/$solr_archive_name"

write_log "Install Apache Solr (version: $SOLR_VERSION)"
write_log "Download URL: $solr_archive_url"
curl -fL --retry 3 --output "$solr_zip_path" "$solr_archive_url" ||
    fail "Solr archive download failed"

[[ -f "$solr_zip_path" ]] ||
    fail "Solr archive download failed: $solr_zip_path"

write_log "Extract Solr archive"
rm -rf -- "$SOLR_INSTALL_DIR"
mkdir -p "$TEMP_DIR/solr"
tar -xzf "$solr_zip_path" -C "$TEMP_DIR/solr" ||
    fail "Solr extraction failed"
mv -- "$TEMP_DIR/solr/solr-$SOLR_VERSION" "$SOLR_INSTALL_DIR"

write_log "Solr $SOLR_VERSION installed to $SOLR_INSTALL_DIR"

# Install Google Chrome
write_log "---- Starting Google Chrome installation"

chrome_deb="$TEMP_DIR/google-chrome-stable_current_amd64.deb"
chrome_installer_url="https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb"

write_log "Downloading Google Chrome from $chrome_installer_url"
curl -fL --retry 3 --output "$chrome_deb" "$chrome_installer_url" ||
    fail "Chrome installer download failed"

[[ -f "$chrome_deb" ]] ||
    fail "Chrome installer download failed: $chrome_deb"

write_log "Installing Google Chrome"
apt-get update
dpkg -i "$chrome_deb" || apt-get install -f -y

write_log "Google Chrome installed"

write_log "SolrWayback and requirements installation complete"
write_log "If screenshot previews are required, verify chrome.command and screenshot.temp.imagedir in $SOLRWAYBACK_USER_HOME/solrwayback.properties"
write_log "Users may need to restart their shell or sign out/in before proceeding."
