#!/bin/bash
# Ricrea l'ambiente della VM 'controller' (Ubuntu 18.04.3 LTS). Eseguito da Vagrant come root.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
E=/vagrant
mkdir -p /opt/essenziali && tar xzf $E/essenziali.tar.gz -C /opt/essenziali
apt-get update && apt-get install -y ca-certificates curl gnupg apt-transport-https locales || true
locale-gen en_US.UTF-8 it_IT.UTF-8 >/dev/null 2>&1 || true
# repository apt e chiavi della VM originale (servono per i pacchetti di terze parti)
mkdir -p /opt/essenziali/etc && tar xzf /opt/essenziali/etc.tar.gz -C /opt/essenziali/etc 2>/dev/null || true
for d in sources.list.d trusted.gpg.d keyrings; do [ -d /opt/essenziali/etc/apt/$d ] && mkdir -p /etc/apt/$d && cp -an /opt/essenziali/etc/apt/$d/. /etc/apt/$d/; done
[ -f /opt/essenziali/etc/apt/trusted.gpg ] && cp -n /opt/essenziali/etc/apt/trusted.gpg /etc/apt/ || true
apt-get update || echo 'ATTENZIONE: qualche repository originale non risponde o manca la chiave'
MANCANTI=''
for p in apt-transport-https ca-certificates curl gnupg-agent software-properties-common; do apt-get install -y $p || MANCANTI="$MANCANTI $p"; done   # pacchetti installati a mano nella VM originale
[ -n "$MANCANTI" ] && echo "PACCHETTI NON INSTALLATI:$MANCANTI" | tee /root/pacchetti_mancanti.txt || true
# configurazioni originali dei servizi (copia di sicurezza di quelle nuove in <dir>.nuova)
# proprietari: l'archivio ha solo uid/gid numerici della VM originale; si traducono per nome
fixown() { find "$1" -print0 | while IFS= read -r -d '' f; do u=$(stat -c %u "$f"); g=$(stat -c %g "$f"); un=$(awk -F: -v u=$u '$3==u{print $1}' /opt/essenziali/etc2/passwd); gn=$(awk -F: -v g=$g '$3==g{print $1}' /opt/essenziali/etc2/group); [ -n "$un" ] && chown -h "$un" "$f" 2>/dev/null; [ -n "$gn" ] && chgrp -h "$gn" "$f" 2>/dev/null; done; true; }
rm -rf /opt/essenziali/etc2 && mkdir -p /opt/essenziali/etc2 && tar xzf /opt/essenziali/etc.tar.gz -C /opt/essenziali/etc2   # riestratta ora che gli utenti dei servizi esistono (proprietari giusti)
for d in apt-transport-https ca-certificates containerd.io docker docker-ce docker-ce-cli gnupg-agent software-properties-common; do if [ -d /opt/essenziali/etc2/$d ]; then [ -d /etc/$d ] && cp -a /etc/$d /etc/$d.nuova; mkdir -p /etc/$d && cp -a /opt/essenziali/etc2/$d/. /etc/$d/; fixown /etc/$d; fi; done
command -v docker >/dev/null || curl -fsSL https://get.docker.com | sh
usermod -aG docker vagrant || true
# home degli utenti originali (senza cache e ambienti virtuali)
mkdir -p /opt/essenziali/home && tar xzf /opt/essenziali/home.tar.gz -C /opt/essenziali/home 2>/dev/null || true
for u in $(ls /opt/essenziali/home 2>/dev/null); do id $u >/dev/null 2>&1 || useradd -m -s /bin/bash $u; cp -a /opt/essenziali/home/$u/. /home/$u/; chown -R $u:$u /home/$u; done
# volumi Docker originali
mkdir -p /opt/essenziali/volumi && tar xzf /opt/essenziali/docker_volumes.tar.gz -C /opt/essenziali/volumi
docker volume create crossbar_config >/dev/null && cp -a /opt/essenziali/volumi/crossbar_config/_data/. /var/lib/docker/volumes/crossbar_config/_data/
docker volume create iotronic-crossbar_anon_node >/dev/null && cp -a /opt/essenziali/volumi/67a5b8fc63865889655f45fbb3c53f138718dd995735654321349b8103e25c1e/_data/. /var/lib/docker/volumes/iotronic-crossbar_anon_node/_data/
docker volume create iotronic-web_config >/dev/null && cp -a /opt/essenziali/volumi/iotronic-web_config/_data/. /var/lib/docker/volumes/iotronic-web_config/_data/
docker volume create iotronic-web_docs >/dev/null && cp -a /opt/essenziali/volumi/iotronic-web_docs/_data/. /var/lib/docker/volumes/iotronic-web_docs/_data/
docker volume create iotronic_config >/dev/null && cp -a /opt/essenziali/volumi/iotronic_config/_data/. /var/lib/docker/volumes/iotronic_config/_data/
docker volume create iotronic_db_data >/dev/null && cp -a /opt/essenziali/volumi/iotronic_db_data/_data/. /var/lib/docker/volumes/iotronic_db_data/_data/
# immagini non piu' disponibili nei registri pubblici, salvate dal disco della VM originale
if [ -f $E/immagini_docker_private.tar.gz ]; then mkdir -p /opt/immagini && tar xzf $E/immagini_docker_private.tar.gz -C /opt/immagini; if [ -f /opt/immagini/manifest.json ]; then docker load -i $E/immagini_docker_private.tar.gz; else for t in /opt/immagini/*.tar; do docker load -i $t; done; fi; fi
# immagini non salvabili dal disco, sostituite da build equivalenti
# sostituti.txt (TAB): immagine originale, file del sostituto, tag del sostituto, [utente proprietario dei volumi nel sostituto]
if [ -f $E/sostituti.txt ]; then
  while IFS=$'\t' read -r img f tag utente; do
    [ -z "$img" ] && continue
    docker image inspect $img >/dev/null 2>&1 || { gunzip -c $E/$f | docker load && docker tag $tag $img; }
    if [ -n "$utente" ]; then  # uid diversi nel sostituto: riassegna i volumi dei servizi che usano l'immagine
      ug=$(docker run --rm --entrypoint sh $img -c "echo \$(id -u $utente):\$(id -g $utente)")
      for v in $(cd $E && docker compose config --format json | python3 -c "import json,sys;c=json.load(sys.stdin);[print(x['source']) for s in c['services'].values() if s.get('image')=='$img' for x in s.get('volumes',[]) if x.get('type')=='volume']"); do
        chown -R $ug /var/lib/docker/volumes/$v/_data
      done
    fi
  done < $E/sostituti.txt
fi
cd $E && docker compose up -d
