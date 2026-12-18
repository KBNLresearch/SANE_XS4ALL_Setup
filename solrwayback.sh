#!/bin/bash
# Adapted from: https://github.com/netarchivesuite/solrwayback/tree/master/src/bundle (Apache 2.0 licensed)
SOLRWAYBACK_DIR="/opt/solrwayback"

show_help() {
    cat <<EOF
Usage: $0 {start|stop|properties|help}

Manage the SolrWayback service.

Commands:
  start, -s             Start Solr and SolrWayback in Tomcat
  stop, -t              Stop SolrWayback in Tomcat and Solr
  properties, -p        Copy property files to \$HOME and update port 8080 to 8081 in those files
  restart, -r           Restart Solr and SolrWayback in Tomcat (stop then start)
  help, -h, --help      Show this help message
EOF
}

check_properties_in_home() {
    local missing_files=""
    local filename

    for filename in solrwayback.properties solrwaybackweb.properties; do
        if [ ! -f "$HOME/$filename" ]; then
            missing_files="${missing_files}${missing_files:+, }$filename"
        fi
    done

    if [ -n "$missing_files" ]; then
        echo "WARNING: The following property files are missing from $HOME: $missing_files"
        echo "Please run '$0 -p' to copy them to your home directory or move them there manually."
        echo "Then restart SolrWayback using '$0 -r'."
    fi
}

# Check if an argument was provided
if [ -z "$1" ]; then
    show_help
    echo "Error: No command provided."
    exit 1
fi

case "$1" in
    help|-h|--help)
        show_help
        ;;
    properties|-p)
        echo "Copying properties to $HOME..."
        for source_file in "$SOLRWAYBACK_DIR/properties/"*.properties; do
            target_file="$HOME/$(basename "$source_file")"
            cp -v "$source_file" "$target_file" &&
                sed -i 's/8080/8081/g' "$target_file"
        done
        ;;
    start|-s)
        check_properties_in_home
        echo "Starting solr..."
        "$SOLRWAYBACK_DIR"/solr-9/bin/solr start -c -m 4g

        echo "Starting SolrWayback in tomcat..."
        "$SOLRWAYBACK_DIR"/tomcat-9/bin/startup.sh

        printf "\n\nStarted SolrWayback\n"
        echo "Access SolrWayback at: http://localhost:8081/solrwayback"
        ;;
    stop|-t)
        echo "Stopping SolrWayback in tomcat..."
        "$SOLRWAYBACK_DIR"/tomcat-9/bin/shutdown.sh

        echo "Stopping solr..."
        "$SOLRWAYBACK_DIR"/solr-9/bin/solr stop

        printf "\n\nStopped SolrWayback\n"
        ;;
    restart|-r)
        "$0" stop
        "$0" start
        ;;
    *)
        echo "Invalid option: $1"
        show_help
        exit 2
        ;;
esac
