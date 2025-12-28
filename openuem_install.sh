#!/usr/bin/env bash

# Copyright (c) 2021-2025 M3d1
# Author: Mehdi BASRI (m3d1)
# License: MIT
# https://github.com/m3d1/docker-scripts/raw/main/LICENSE
# date: 28/12/2025
# openemu version : 0.11.0
# bash -c "$(wget -qLO - https://github.com/M3d1/docker-scripts/openuem/raw/main/misc/openuem_install.sh)"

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
#Working directory
WORKING_DIRECTORY="/home/$USER"
##Variable
UEM_DB_PORT="5434"
UEM_DB_USER="openuem"
UEM_DB_PASSWORD="0pEnUemP55w0d"
UEM_DB_NAME="openuem"
UEM_CERT_ORGNAME="OpenUEM"
UEM_CERT_ORGPROVINCE="Meknes"
UEM_CERT_ORGLOCALITY="Meknes"
UEM_CERT_ORGADDRESS="2 IMM 13 Av DRISS II VN"
UEM_CERT_ORGCOUNTRY="MA"
UEM_TZ=Africa/Casablanca
UEM_DOMAIN=thinkit.local
UEM_CNL_JWT_KEY=$(openssl rand -base64 48 | cut -c1-12 )

#System informations  TO BE DELETED
INTERFACE=$(ip route | awk 'NR==1 {print $5}')
IPADRESS=$(ip addr show $INTERFACE | grep inet | awk '{ print $2; }' | sed 's/\/.*$//' | head -n 1)
HOST=$(hostname)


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
if docker ps | grep -q "portainer"; then
    m_warn " Portainer is already existing and running."
    m_ok " PORTAINER INSTALLATION SKIPPED"
else
    m_info "Portainer does not exist on this docker server."
    #portainer docker installation config
  mkdir -p $WORKING_DIRECTORY/portainer
  #docker-compose.yaml file for portainer
  cat <<EOF > $WORKING_DIRECTORY/portainer/portainer-compose.yaml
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
        #command: --admin-password $PORTAINER_PASSWORD
    volumes:
      portainer_data:
        name: portainer_data
    networks:
      default:
        name: portainer_network
EOF
  m_info "Creating directory for portainer $WORKING_DIRECTORY/portainer"
  cd $WORKING_DIRECTORY/portainer
  m_info "installing portainer"
  sudo docker compose -f portainer-compose.yaml up -d
  m_ok "PORTAINER INSTALLATION COMPLETED \n"
fi

}

function check_dns(){
m_info "Testing DNS records before proceeding with the installation !"
TARGETS=("ocsp.$UEM_DOMAIN" "nats.$UEM_DOMAIN" "console.$UEM_DOMAIN")

for TARGET in "${TARGETS[@]}"
do
    m_info "Checking : $TARGET"
    DNS_CHECK=$(dig +short "$TARGET")

    if [ -n "$DNS_CHECK" ]; then
       m_ok "dns record for : $TARGET , have been found"
    else
      m_err "dns record for : $TARGET , have not been found!"
      m_warn "Add the following record to your dns Server : $TARGET, this server IP address is : $IPADRESS"
    fi
done
}


function install_openuem(){
read -r -p "Would you like to proceed with the custom installation parameters? <y/N> " QINSTALL
if [[ ${QINSTALL,,} =~ ^(y|yes)$ ]]; then
  read -r -p "Enter the database Name  (eg. uemdb):" UEM_DB_NAME
  read -r -p "Enter the database Port (eg. 5434):" UEM_DB_PORT
  read -r -p "Enter the database username (eg. uemuser):" UEM_DB_USER
  read -r -p "would you like to set a personal superadmin password (y/N) :" prompt
  if [[ "${prompt,,}" =~ ^(y|yes)$ ]]; then
        read -r -p "Prompt your new Password :" UEM_DB_PASSWORD
  else
    UEM_DB_PASSWORD=$(openssl rand -base64 48 | cut -c1-12 )
  fi
  m_warn "Enter the domain Name not the FQDN bellow:"
  read -r -p "Enter your domain :" UEM_DOMAIN
  read -r -p "Enter your timezone ( Africa/Casablanca) :" UEM_TZ

  read -r -p "Prompt your Organization Name (eg. ACME):" UEM_CERT_ORGNAME
  read -r -p "Prompt your Organization Province (eg. Casablanca):" UEM_CERT_ORGPROVINCE
  read -r -p "Prompt your Organization City (eg. Casablanca):" UEM_CERT_ORGLOCALITY
  read -r -p "Prompt your Organization Address :" UEM_CERT_ORGADDRESS
  read -r -p "Prompt your Organization Country (eg. MA) :" UEM_CERT_ORGCOUNTRY

else 
  m_warn "proceeding with  default params installation \n"  

fi

m_info "Cloning the repo from Github"
git clone https://github.com/open-uem/openuem-docker.git $WORKING_DIRECTORY/openuem

m_info "Generating the Configuration file"
cd $WORKING_DIRECTORY/openuem/
cat <<EOF > .env
# database
DATABASE_PORT=$UEM_DB_PORT
DATABASE_USER=$UEM_DB_USER
DATABASE_PASSWORD=$UEM_DB_PASSWORD
DATABASE_DB_NAME=$UEM_DB_NAME

# general
OPENUEM_DATABASE_URL="postgres://\${DATABASE_USER}:\${DATABASE_PASSWORD}@db:\${DATABASE_PORT}/\${DATABASE_DB_NAME}"
OPENUEM_ORGNAME="$UEM_CERT_ORGNAME"
OPENUEM_ORGPROVINCE="$UEM_CERT_ORGPROVINCE"
OPENUEM_ORGLOCALITY="$UEM_CERT_ORGLOCALITY"
OPENUEM_ORGADDRESS="$UEM_CERT_ORGADDRESS"
OPENUEM_ORGCOUNTRY="$UEM_CERT_ORGCOUNTRY"
TZ=$UEM_TZ
OPENUEM_DOMAIN=$UEM_DOMAIN

# reverse proxy
REVERSE_PROXY_HOST=
REVERSE_PROXY_CONSOLE_PORT=
REVERSE_PROXY_AUTH_PORT=

# nats
NATS_PORT="4433"
NATS_HOST="nats.\${OPENUEM_DOMAIN}"

# ocsp
OCSP_HOST="ocsp.\${OPENUEM_DOMAIN}"
OCSP_PORT="8000"
OCSP_URL="http://\${OCSP_HOST}:\${OCSP_PORT}"

# console
CONSOLE_HOST="console.\${OPENUEM_DOMAIN}"
CONSOLE_PORT=1323
CONSOLE_AUTH_PORT=1324
CONSOLE_JWT_KEY=$UEM_CNL_JWT_KEY
CONSOLE_RE_ENABLE_CERTIFICATES_AUTH=
CONSOLE_RE_ENABLE_PASSWD_AUTH=
CONSOLE_RESET_OPENUEM_USER=

# variables caculated from previous settings
OPENUEM_NATS_SERVERS="\${NATS_HOST}:\${NATS_PORT}"

EOF

check_dns

read -r -p "Would you like to check installation parameters? <y/N> " QINSTALL
if [[ ${QINSTALL,,} =~ ^(y|yes)$ ]]; then
  cat .env

  read -r -p "Would you like to proceed with the these installation parameters? <y/N> " QINSTALL
  if [[ ${QINSTALL,,} =~ ^(y|yes)$ ]]; then
  m_ok "installation params Confirmed \n"
  else 
  m_err "installation params declined \n"
  exit 1
  fi
fi

#reverse proxy
read -r -p "would you like to use Caddy as a reverse Proxy (y/N) :" prompt
if [[ "${prompt,,}" =~ ^(y|yes)$ ]]; then
  m_info "Caddy will be Configured as a Reverse Proxy"
  cat "  - compose.caddy.yml" >> $WORKING_DIRECTORY/openuem/compose.yml
else
  m_warn "Caddy Installation skipped"
fi


m_info " Building Containers"
docker compose up -d --build 
#docker compose --profile init up -d --build && docker compose --profile openuem up -d --build
}

function save_credentials()
{
cat <<EOF > $WORKING_DIRECTORY/openuem/openuem.cred
=======> OPEN UEM installation details  <=======
you can connect to portainer using the following information:
https://$IPADRESS:9443 or https://$UEM_DOMAIN:9443
login: admin

OpenUEM is configured as bellow:
Console : http://$UEM_DOMAIN:1323 or https://$UEM_DOMAIN if your are using caddy as proxy 
"Console JWT token: $UEM_CNL_JWT_KEY"
Credentials: Certificate Authentication
Certificates can be retrieved on the OPENUEM Source Directory : $WORKING_DIRECTORY/openuem/users/admin.pfx
Default password for Admin.pfx is: changeit 
OSCP SERVER: http://$UEM_DOMAIN:8000  
NATS SERVER: http://$UEM_DOMAIN:8000  
OSCP SERVER: http://$UEM_DOMAIN:8000 

Database: Postgresql 17 
database name: $UEM_DB_NAME port: $UEM_DB_PORT 
database password: $UEM_DB_PASSWORD 
username: $UEM_DB_USER 
password: $UEM_DB_PASSWORD 
<==========================================>

you can rebuild the solution by using the following command
docker compose down
sudo rm -rf certificates
docker volume rm openuem_jetstream openuem_pgdata
docker compose docker compose up -d --build 
<==========================================>
EOF
}

function display_credentials()
{
m_info "=======> OPEN UEM installation details  <======="
m_info "you can connect to portainer using the following information:"
m_info "https://$IPADRESS:9443 or https://$UEM_DOMAIN:9443" 
m_info "login: admin" 
echo ""
m_info "OpenUEM is configured as bellow:"
m_info "Console : http://$UEM_DOMAIN:1323 or https://$UEM_DOMAIN if your are using caddy as proxu" 
m_info "Console JWT token: $UEM_CNL_JWT_KEY"
echo ""
m_info "Credentials: Certificate Authentication" 
m_warn "Certificates can be retrieved on the OPENUEM Source Directory : $WORKING_DIRECTORY/openuem/users" 
m_warn "Default password for Admin.pfx is : changeit " 
m_info "OSCP SERVER: http://$UEM_DOMAIN:8000 " 
m_info "NATS SERVER: http://$UEM_DOMAIN:8000 " 
m_info "OSCP SERVER: http://$UEM_DOMAIN:8000 " 
echo ""
m_info "Database: Postgresql 17 "
m_info "database name: $UEM_DB_NAME port: $UEM_DB_PORT "
m_info "database password: $UEM_DB_PASSWORD "
m_info "username: $UEM_DB_USER "
m_info "password: $UEM_DB_PASSWORD "
m_info "<==========================================>"
echo ""
m_ok "Credentials can be retreived by typing cat $WORKING_DIRECTORY/openuem/opeuem.cred"
}


m_info "Check for internet Connection"
until ping -c 1 google.com | grep -q "bytes from"
do
  m_warn "No internet Connection, still waiting..."
  sleep 5
done
m_ok "Online !"

m_info "DOCKER INSTALLATION"
docker_install
m_ok "DOCKER INSTALLATION COMPLETED \n"
m_info "PORTAINER INSTALLATION"
read -r -p "Would you like to install Portainer Community Edition ? <y/N> " QHOST
if [[ ${QHOST,,} =~ ^(y|yes)$ ]]; then
install_portainer
else 
m_info "PORTAINER INSTALLATION SKIPPED \n"
fi

m_info "OPEUEM INSTALLATION"
install_openuem
m_ok "OPEUEM INSTALLATION COMPLETED"

save_credentials
display_credentials