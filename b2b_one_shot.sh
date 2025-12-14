#!/bin/bash

# Définition des couleurs du dégradé
B1='\033[1;34m' # Bleu foncé
B2='\033[1;36m' # Bleu clair
C1='\033[0;35m' # MAGENTA
C2='\033[1;36m' # Cyan clair
NC='\033[0m'    # Reset
#en sah j'ai changer les couleurs et j'ai oublier de les noter ducoup c'est plus les bonnes

# --- Construction du logo avec dégradé ---
L1="${B1}   ___                        ___________                                __   ${NC}"
L2="${B2}   \_ |__   ___________  ____  \_____  \_ |__   ___________  ____   _____/  |_ ${NC}"
L3="${C1}    | __ \ /  _ \_  __ \/    \  /  ____/| __ \_/ __ \_  __ \/  _ \ /  _ \   __\\\\${NC}"
L4="${C1}    | \_\ (  <_> )  | \/   |  \/       \| \_\ \  ___/|  | \(  <_> |  <_> )  |  ${NC}"
L5="${C1}    |___  /\____/|__|  |___|  /\_______ \___  /\___  >__|   \____/ \____/|__|  ${NC}"
L6="${B2}        \/                  \/         \/   \/      \/                         ${NC}"

LOGO="${L1}\n${L2}\n${L3}\n${L4}\n${L5}\n${L6}"

# --- Formatage final ---
FINAL_MSG=$(cat << EOF
$LOGO

EOF
)
echo -e "$FINAL_MSG"
CURRENT_USER=$(logname)
echo "installation de sudo"
if [ "$(id -u)" -ne 0 ]; then
   echo "ERREUR: Ce script doit être exécuté en tant que root."
   exit 1
fi
apt-get update && apt-get install -y sudo
if [ $(dpkg -l | grep -c sudo) -gt 0 ]; then
    echo "✅ Sudo est installé"
else
    echo "❌ Sudo n'est pas installé correctement"
    exit 1	
fi
sudo usermod -aG sudo $CURRENT_USER
if [ $(getent group sudo | grep -c "\<$CURRENT_USER\>") -gt 0 ]; then
    echo "L'utilisateur $CURRENT_USER appartient au groupe sudo."
else
    echo "L'utilisateur $CURRENT_USER ne fait pas partie de sudo."
    exit 1
fi

mkdir /var/log/sudo
tee /etc/sudoers.d/born2beroot_rules << 'RULES'
Defaults passwd_tries=3
Defaults badpass_message="Wrong password. Silence is golden, but logs are forever."
Defaults log_input, log_output
Defaults iolog_dir="/var/log/sudo"
Defaults requiretty
Defaults secure_path="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
RULES
chmod 440 /etc/sudoers.d/born2beroot_rules
echo "✅ Configuration visudo terminée."		
echo "Installation de ssh"
apt-get install -y openssh-server
sed -i 's/#Port 22/Port 4242/' /etc/ssh/sshd_config
sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config
systemctl restart ssh

echo "Installation du firewall 🧱"
apt-get install -y ufw
if dpkg -s ufw | grep -q "Status: install ok installed"; then
    echo "✅ Le paquet ufw est installé."
else
    echo "❌ Le paquet ufw n'est PAS installé ou pas correctement."
    exit 1
fi
sudo ufw allow 4242
echo "y" | sudo ufw enable
if [ $(sudo ufw status | grep -c '4242.*ALLOW') -ge 1 ]; then
		echo "✅ Le port 4242 est ouvert dans UFW."
else
		echo "❌ Le port 4242 n'est pas ouvert dans UFW."
fi
echo "backup des fichiers de mots de passes ou cas ou je fait de la merde"
cp /etc/login.defs /etc/login.defs.bak
cp /etc/pam.d/common-password /etc/pam.d/common-password.bak
echo "Configuration des regles d'exppiration"
sed -i 's/^PASS_MAX_DAYS\s\+[0-9]\+/PASS_MAX_DAYS\t30/' /etc/login.defs
sed -i 's/^PASS_MIN_DAYS\s\+[0-9]\+/PASS_MIN_DAYS\t2/' /etc/login.defs
chage -M 30 -m 2 -W 7 "$CURRENT_USER"
echo "bon la j'ai un peu la flemme verifie que ce soit les bonnes valeurs"
grep -E 'PASS_MAX_DAYS|PASS_MIN_DAYS|PASS_WARN_AGE' /etc/login.defs
chage -l "$CURRENT_USER"
read -p "t'as verifier on peut passer a la suite sinon modifie manuellement ce qui n'as pas ete pris en compte. appuie sur entrer pour continuer"
echo "--- Installation de libpam-pwquality ---"
apt install -y libpam-pwquality
if dpkg -s libpam-pwquality | grep -q "Status: install ok installed"; then
		echo "libpam-pwquality installé avec succès."
else
		echo "Erreur lors de l'installation de libpam-pwquality. Arrêt du script."
		exit 1
fi
POLICY_OPTIONS="minlen=10 ucredit=-1 dcredit=-1 maxrepeat=3 reject_username difok=7 enforce_for_root"
sed -i "/^password.*requisite.*pam_pwquality\.so/c\password\t\trequisite\t\t\tpam_pwquality.so retry=3 $POLICY_OPTIONS" /etc/pam.d/common-password
grep "pam_pwquality.so" /etc/pam.d/common-password
read -p "pareil je te laisse verifier manuellement. appuie sur entrer pour continuer"