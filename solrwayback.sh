#!/bin/bash
# Adapted from: https://github.com/netarchivesuite/solrwayback/tree/master/src/bundle (Apache 2.0 licensed)
SOLRWAYBACK_DIR="/opt/solrwayback"

show_help() {
    cat <<EOF
Usage: $0 {start|stop|properties|help}

Manage the SolrWayback service.

Commands:
  start                 Start Solr and SolrWayback in Tomcat
  stop                  Stop SolrWayback in Tomcat and Solr
  properties, -p, --properties
                        Copy property files to \$HOME and update port 8080 to 8081 in those files
  help, -h, --help      Show this help message
EOF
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
    properties|-p|--properties)
        echo "Copying properties to $HOME..."
        for source_file in "$SOLRWAYBACK_DIR/properties/"*.properties; do
            target_file="$HOME/$(basename "$source_file")"
            cp -v "$source_file" "$target_file" &&
                sed -i 's/8080/8081/g' "$target_file"
        done
        ;;
    start)
        echo "Starting solr..."
        "$SOLRWAYBACK_DIR"/solr-9/bin/solr start -c -m 4g

        echo "Starting SolrWayback in tomcat..."
        "$SOLRWAYBACK_DIR"/tomcat-9/bin/startup.sh

        printf "\n\nStarted SolrWayback\n"
        echo "Access SolrWayback at: http://localhost:8081/solrwayback"
        ;;
    stop)
        echo "Stopping SolrWayback in tomcat..."
        "$SOLRWAYBACK_DIR"/tomcat-9/bin/shutdown.sh

        echo "Stopping solr..."
        "$SOLRWAYBACK_DIR"/solr-9/bin/solr stop

        printf "\n\nStopped SolrWayback\n"
        ;;
    *)
        echo "Invalid option: $1"
        show_help
        exit 2
        ;;
esac
