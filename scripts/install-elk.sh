#!/usr/bin/env bash
# Installs Elasticsearch + Kibana 9.x on Ubuntu Server and starts Elasticsearch
# with a memory-capped heap, suitable for a resource-limited lab VM.
set -euo pipefail

sudo apt update
sudo apt install -y apt-transport-https curl gpg

curl -fsSL https://artifacts.elastic.co/GPG-KEY-elasticsearch | sudo gpg --dearmor -o /usr/share/keyrings/elastic.gpg
echo "deb [signed-by=/usr/share/keyrings/elastic.gpg] https://artifacts.elastic.co/packages/9.x/apt stable main" | sudo tee /etc/apt/sources.list.d/elastic-9.x.list
sudo apt update
sudo apt install -y elasticsearch kibana

# Cap the Elasticsearch heap — adjust for your VM's RAM
printf -- "-Xms3g\n-Xmx3g\n" | sudo tee /etc/elasticsearch/jvm.options.d/heap.options
sudo systemctl enable --now elasticsearch

# Listen on the lab network address — edit before running
echo 'server.host: "192.168.56.10"' | sudo tee -a /etc/kibana/kibana.yml
sudo /usr/share/kibana/bin/kibana-encryption-keys generate -q | sudo tee -a /etc/kibana/kibana.yml

sudo /usr/share/elasticsearch/bin/elasticsearch-create-enrollment-token -s kibana
sudo systemctl enable --now kibana

echo "Done. Open http://<this-host>:5601 and verify the login page loads."
echo "Then: sudo /usr/share/kibana/bin/kibana-verification-code"
