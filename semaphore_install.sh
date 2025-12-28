
#!/usr/bin/env bash

# Copyright (c) 2021-2025 M3d1
# Author: Mehdi BASRI (m3d1)
# License: MIT
# https://github.com/m3d1/docker-scripts/raw/main/LICENSE
# Execute the script inside yout virtual machine
# date: 28/12/2025
# bash -c "$(wget -qLO - https://github.com/M3d1/docker-scripts/semaphore-ui/raw/main/misc/semaphore_install.sh)"

set -e
function header_info {
  clear
  cat <<"EOF"

                                                          
EOF
}   

YW=$(echo "\033[33m")
BL=$(echo "\033[36m")
RD=$(echo "\033[01;31m")
GN=$(echo "\033[1;92m")
CL=$(echo "\033[m")
BFR="\\r\\033[K"
HOLD="-"
CM="${GN}✓${CL}"
set -e
header_info
echo "Loading..."
function m_info() {
  local msg="$1"
  echo -e "${BL}${msg}${CL}"
}

function m_ok() {
  local msg="$1"
  echo -e "${BFR} ${CM} ${GN}${msg}${CL}"
}

function m_warn() {
  local msg="$1"
  echo -e "${YW}${msg}${CL}"
}
function m_err() {
  local msg="$1"
  echo -e "${RD}${msg}${CL}"
}

#Current User
USER=$(whoami)

#PORTAINER PASSWORD
PORTAINER_PASSWORD=$(openssl rand -base64 48 | cut -c1-12 )

#SEMAPHORE VARIABLES
SEMAPHORE_EMAIL="admin@localhost"
SEMAPHOREDBPASS=QUsc1GCj9DH 
#$(openssl rand -base64 48 | cut -c1-12 )
SEMAPHORE_ADMIN=$(openssl rand -base64 48 | cut -c1-12 )
SEMAPHORE_TOKEN="C00sziaz0AEirm2aTvbXJj+2esvDCDnugzlrEnLMjc0="

#files path variables
PORTAINER_CONFIG="/home/$USER/portainer/portainer-compose.yaml"
SEMAPHORE_CONFIG="/home/$USER/semaphore/docker-compose.yaml"
DOCKERFILE_CONFIG="/home/$USER/semaphore/dockerfile"
OCI_CONFIG="/home/$USER/home_runner/.oci/config"

#OCI Variables
OCI_USER_OCID=""
OCI_FINGERPRINT=""
OCI_REGION="eu-frankfurt-1"
OCI_TENANCY_OCID=""

#System informations
INTERFACE=$(ip route | awk 'NR==1 {print $5}')
IPADRESS=$(ip addr show $INTERFACE | grep inet | awk '{ print $2; }' | sed 's/\/.*$//' | head -n 1)
HOST=$(hostname)

function oci_vars(){
    read -r -p "Would you like to set oci cli variables now ? <y/N> " QOCI
    if [[ ${QCI,,} =~ ^(y|yes)$ ]]; then
    read -r -p "Enter  your OCI USER OCID: " OCI_USER_OCID
    read -r -p "Enter  your OCI FINGERPRINT: " OCI_FINGERPRINT
    read -r -p "Enter  your OCI REGION  (default : eu-frankfurt-1): " OCI_REGION
    read -r -p "Enter  your OCI TENANCY ID: " OCI_TENANCY_OCID
    m_warn "do not fortget to upload your certificate to /home/$USER/.oci/ \n"
    else 
    m_info "OCI variables skipped \n"
    m_warn "Remember to set variables later on /home/$USER/.oci/config"
    fi
}

function preinstall_warning(){
  m_warn "Before proceeding with the installation of this environment make sure to prepare your Oracle instance access first"
  m_warn "the following information are mendatory to use Semaphore UI with Oracle OCI "
  m_warn " USER OCID, OCI FINGERPRINT , OCI REGION ? OCI TENANCY ID "
  m_info "you can either provide them now or later after \n" 
}

function docker_install() {
m_info "Check for existing Docker compose installation"  
if docker compose version &> /dev/null; then
    version=$(docker compose version)
    m_ok "Docker Compose (v2) is already installed on this server, your current version is: $version"
else
    m_warn "Docker is not installed on this server"
    # Add Docker's official GPG key:
sudo apt update && sudo apt full-upgrade
m_info "Installing dependencies"
sudo apt install python3-pip gcc musl-dev python3-dev libffi-dev cargo ca-certificates curl -y
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# Add the repository to Apt sources:
m_info "Adding Docker repo sources"
sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF
m_info "Installing Docker compose"
sudo apt update && sudo apt upgrade
sudo apt install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin -y
    
fi
}

function install_portainer(){
m_info "Checking if portainer is already installed on this computer"  
if docker compose ps | grep -q "portainer"; then
    m_ok " Portainer is already existing and running."
    version=$(docker images | grep portainer | awk '{print $2}')
    m_info "your current portainer version is: $version"
else
    m_info "Portainer does not exist on this docker server."
    #portainer docker installation config
  mkdir -p /home/$USER/portainer
  #docker-compose.yaml file for portainer
  cat <<EOF > $PORTAINER_CONFIG
    services:
      portainer:
        container_name: portainer
        image: portainer/portainer-ce:lts
        restart: always
        volumes:
          - /var/run/docker.sock:/var/run/docker.sock
          - portainer_data:/data
        ports:
          - 9443:9443
          - 8000:8000  # Remove if you do not intend to use Edge Agents
        #command: --admin-password $PORTAINER_PASSWORD
    volumes:
      portainer_data:
        name: portainer_data
    networks:
      default:
        name: portainer_network
EOF
  m_info "Creating directory for portainer /home/$USER/portainer"
  cd /home/$USER/portainer
  m_info "installing portainer"
  sudo docker compose -f portainer-compose.yaml up -d
fi

}

function prepare_directories(){
  #Create LocalRepo
  cd /home/$USER
  # local repo for semaphore ui
  mkdir -p localrepo
  sudo chown -R 1001:1001 /home/$USER/localrepo
  sudo chmod -R u+rwX,g+rwX /home/$USER/localrepo
  # semaphore docker installation config
  mkdir -p semaphore
  #home runner mount colume
  mkdir -p home_runner
  #OCI Cli configuration directory
  m_info "Creating .oci directory"
  mkdir -p /home/$USER/home_runner/.oci

}

function prepare_docker_images(){
  #docker-compose.yaml file
  m_info "Docker-compose file for sempahore ui, runner , mysql server"
  cat <<EOF > $SEMAPHORE_CONFIG
    services:
        sema4-db:
            #image: mysql:8
            image: mysql:8-debian
            environment:
                MYSQL_USER: userDB
                MYSQL_PASSWORD: wEonIglo2RN301S1d8
                MYSQL_DATABASE: semaphoreDB
                MYSQL_RANDOM_ROOT_PASSWORD: yes
            volumes:
                - semaphore_mysql:/var/lib/mysql
            networks:
                - semaphore_network
        semaphore:
            ports:
                - 3000:3000
            depends_on:
                - sema4-db
            restart: unless-stopped
            image: semaphoreui/semaphore:v2.16.43-powershell7.5.0
            environment:
                SEMAPHORE_DB_DIALECT: mysql
                SEMAPHORE_DB_HOST: sema4-db
                SEMAPHORE_DB_NAME: semaphoreDB
                SEMAPHORE_DB_USER: userDB
                SEMAPHORE_DB_PASS: wEonIglo2RN301S1d8
                SEMAPHORE_ADMIN: admin
                SEMAPHORE_ADMIN_PASSWORD: $SEMAPHORE_ADMIN
                SEMAPHORE_ADMIN_NAME: admin
                SEMAPHORE_ADMIN_EMAIL: $SEMAPHORE_EMAIL
                SEMAPHORE_USE_REMOTE_RUNNER: "True"
                SEMAPHORE_RUNNER_REGISTRATION_TOKEN: $SEMAPHORE_TOKEN
            volumes:
                - semaphore_data:/var/lib/semaphore
                - semaphore_config:/etc/semaphore
                - semaphore_tmp:/tmp/semaphore
                - /home/$USER/localrepo/:/opt/localrepo
            networks:
                - semaphore_network
        semaphore-runner:
            build: .
            image: custom-runner
            #image: semaphoreui/runner:latest # Use the community runner image
            depends_on:
              - semaphore
            restart: unless-stopped
            environment:
              SEMAPHORE_WEB_ROOT: "http://semaphore:3000"
              SEMAPHORE_RUNNER_REGISTRATION_TOKEN: $SEMAPHORE_TOKEN
              SEMAPHORE_RUNNER_PRIVATE_KEY_FILE: "/var/lib/semaphore/runner.key"
            volumes:
              # Map a local directory to persist the runner key and configuration
              #- ./semaphore_runner_data:/var/lib/semaphore
              - semaphore_runner_data:/var/lib/semaphore
              - /home/$USER/home_runner:/home/semaphore
              - /home/$USER/localrepo/:/opt/localrepo
            networks:
              - semaphore_network # Ensure both services are on the same network
    volumes:
        semaphore_data:
        semaphore_config:
        semaphore_tmp:
        semaphore_mysql:
        semaphore_runner_data:
    networks:
        semaphore_network: {driver: "bridge"}
EOF
  
#dockerfile
m_info "Docker Customization for sempahore runner"
cat <<'EOF' > "$DOCKERFILE_CONFIG"
FROM semaphoreui/runner:latest

# L'image d'origine peut être non-root; on élève les privilèges pour l'installation
USER root

# Eviter le cache pip dans l'image
ENV PIP_NO_CACHE_DIR=1

# Paquets runtime + toolchain de build (layer virtuel .build-deps),
# upgrade pip/setuptools/wheel, installation Azure CLI + OCI CLI, nettoyage.
RUN set -eux; \
    if [ -f /etc/alpine-release ]; then \
        # Runtime nécessaire en production
        apk add --no-cache \
            python3 py3-pip bash curl ca-certificates libffi openssl; \
        # Toolchain de build temporaire (sera supprimé après)
        apk add --no-cache --virtual .build-deps \
            gcc musl-dev python3-dev libffi-dev openssl-dev linux-headers cargo; \
        # Mettre à jour pip/setuptools/wheel pour éviter les erreurs de wheels
        python3 -m pip install --upgrade pip setuptools wheel; \
        # Installer Azure CLI et Oracle OCI CLI
        pip3 install azure-cli oci-cli; \
        # Nettoyage: retirer le toolchain de build
        apk del .build-deps; \
    else \
        apt-get update; \
        DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
            python3 python3-pip python3-venv \
            ca-certificates curl bash \
            build-essential python3-dev libffi-dev libssl-dev cargo; \
        python3 -m pip install --upgrade pip setuptools wheel; \
        pip3 install azure-cli oci-cli; \
        apt-get purge -y build-essential python3-dev libffi-dev libssl-dev cargo || true; \
        apt-get autoremove -y; \
        rm -rf /var/lib/apt/lists/*; \

    fi

# (Optionnel) Revenir à l'utilisateur par défaut de l'image si nécessaire
# USER runner

# (Optionnel) Healthcheck simple
# HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
#   CMD python3 -V && pip3 -V || exit 1
EOF


  #oci config file
m_info "OCI Configuration file"
cat <<EOF > $OCI_CONFIG
[DEFAULT]
user=$OCI_USER_OCID
fingerprint=$OCI_FINGERPRINT
region=$OCI_REGION
tenancy=$OCI_TENANCY_OCID
key_file=~/.oci/key.pem
EOF
}

function install_images(){
  cd /home/$USER/semaphore
  m_info "Building custom image of Semphore UI, installaing Semaphore UI"
  sudo docker compose build 
  sudo docker compose up -d
}

function save_credentials()
{
cat <<EOF > /home/$USER/semaphore/semaphore.cred
=======> Sempahore UI installation details  <=======
you can connect to portainer using the following information:
https://$IPADRESS:9443 or https://$HOST.domain.root:9443
login: admin
password: $PORTAINER_PASSWORD

Sempahore UI is configured as bellow:
http://$IPADRESS:3000 or http://$HOST.domain.root:3000
login: admin 
password: $SEMAPHORE_ADMIN 
<==========================================>
EOF
}

function display_credentials()
{

m_info "=======> Sempahore UI installation details  <======="
m_info "you can connect to portainer using the following information:"
m_info "https://$IPADRESS:9443 or https://$HOST.domain.root:9443" 
m_info "login: admin" 
m_info "password: $PORTAINER_PASSWORD " 
echo ""
m_info "Sempahore UI is configured as bellow:"
m_info "http://$IPADRESS:3000 or http://$HOST.domain.root:3000" 
m_info "login: admin" 
m_info "password: $SEMAPHORE_ADMIN " 
m_info "<==========================================>"
echo ""
m_ok "Credentials can be retreived by typing cat /home/$USER/semaphore/semaphore.cred"
}

function oci_postinstall(){
  

  cat <<'EOF' > "/home/$USER/home_runner/oci_accountsetup.sh"
  #!/usr/bin/env bash
  echo "Changing permissions to certificate file to be read only \n"
  sudo chmod 600 /home/semaphore/.oci/key.pem
  echo "Repairing file permissions to make OCI cli work \n"
  oci setup repair-file-permissions --file /home/semaphore/.oci/config
  oci setup repair-file-permissions --file /home/semaphore/.oci/key.pem
EOF

sudo chmod +x /home/$USER/home_runner/oci_accountsetup.sh
}

# ------------------------------------------------------------------- #

#Add Warning to prepare requirements
preinstall_warning
read -r -p "Would you like to proceed with the installation ou cancel it ? <y/N> " QINSTALL
if [[ ${QINSTALL,,} =~ ^(y|yes)$ ]]; then
m_ok "proceeding with installation \n"
else 
m_err "Installation Aborted"
exit 1
fi

# if[[ "$(id -u)" -ne 0 ]]
# then
# m_err "You should run this script using root prilleges, using sudo command"
# exit 1
# else
# m_ok "Root Privilleges grant"
# fi

m_info "Check for internet Connection"
until ping -c 1 google.com | grep -q "bytes from"
do
  m_warn "No internet Connection, still waiting..."
  sleep 5
done
m_ok "Online !"

m_info "installing docker compose"
docker_install
m_ok "Docker Compose Installation Completed"
m_info "Portainer installation"
read -r -p "Would you like to install Portainer Community Edition ? <y/N> " QHOST
if [[ ${QHOST,,} =~ ^(y|yes)$ ]]; then
install_portainer
else 
m_info "Portainer Installation skipped"
fi

m_info "Preparing Directories and Configuration for Semaphore UI"
prepare_directories
m_ok "Directories Creation Completed"
prepare_docker_images
m_ok "Semaphore UI Configuration Completed"

m_info "Semaphore UI Installation"
install_images
m_ok "Semaphore UI Installation Completed"

m_info "OCI Configuration"
read -r -p "Would you like to configure OCI CLI now ? <y/N> " QCONFIG
if [[ ${QCONFIG,,} =~ ^(y|yes)$ ]]; then
oci_vars
else 
m_info "OCI Configuration skipped!"
fi

save_credentials
display_credentials
oci_postinstall



# ------------------------------------------------------------------- #

# ------------------------------------------------------------------- #





# ------------------------------------------------------------------- #
