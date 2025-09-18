# Update and Install Dependencies
apt update -y && apt install p7zip-full vim tree 2to3 python3-enchant libbz2-dev libssl-dev libncurses5-dev libffi-dev libreadline-dev libsqlite3-dev liblzma-dev python3-dev -y

# Create Directories
mkdir -p tools/pack tools/hashcat-utils rules wordlists

# Download Rules
cp hashcat/rules/* rules
wget https://raw.githubusercontent.com/lachlan2k/unicorn-rules/refs/heads/main/unicorn%20rules/SuperUnicorn.rule -O rules/SuperUnicorn.rule
wget https://github.com/stealthsploit/OneRuleToRuleThemStill/raw/main/OneRuleToRuleThemStill.rule -O rules/OneRuleToRuleThemStill.rule
wget https://github.com/praetorian-inc/Hob0Rules/raw/master/hob064.rule -O rules/hob064.rule

# Download Wordlists
wget http://downloads.skullsecurity.org/passwords/rockyou.txt.bz2 -O /tmp/rockyou.txt.bz2
7z x /tmp/rockyou.txt.bz2 -owordlists/
rm /tmp/rockyou.txt.bz2
# wget https://download.weakpass.com/wordlists/1927/cyclone.hashesorg.hashkiller.combined.txt.7z -O /tmp/cyclone.hashesorg.hashkiller.combined.txt.7z
# 7z x /tmp/cyclone.hashesorg.hashkiller.combined.txt.7z -owordlists/
# rm /tmp/cyclone.hashesorg.hashkiller.combined.txt.7z

# Hashcat install (latest release from source)
TAG=$(wget -qO- https://api.github.com/repos/hashcat/hashcat/releases/latest | grep tag_name | cut -d '"' -f4)
wget -q -O /tmp/hashcat.tar.gz https://github.com/hashcat/hashcat/archive/refs/tags/${TAG}.tar.gz
tar xzf /tmp/hashcat.tar.gz -C /tmp
SRCDIR="/tmp/hashcat-${TAG#v}"
make clean -C "$SRCDIR" && make -C "$SRCDIR"
make install -C "$SRCDIR"

# Download Prince Processor (latest release from source)
git -C /tmp clone https://github.com/hashcat/princeprocessor.git
gcc /tmp/princeprocessor/src/pp.c
make -C /tmp/princeprocessor/src/
mv /tmp/princeprocessor/src/pp64.bin tools/hashcat-utils/princeprocessor.bin

# Download Pack 
git -C /tmp clone https://github.com/iphelix/pack.git
for f in /tmp/pack/*.py; do
    2to3 -w "$f"
done
mv /tmp/pack/*.py tools/pack

# Download Hashcat Utils (latest release from source)
UTILS_TAG=$(wget -qO- https://api.github.com/repos/hashcat/hashcat-utils/releases/latest | grep tag_name | cut -d '"' -f4)
wget -q -O /tmp/hashcat-utils.tar.gz https://github.com/hashcat/hashcat-utils/archive/refs/tags/${UTILS_TAG}.tar.gz
tar xzf /tmp/hashcat-utils.tar.gz -C /tmp
UTILS_SRCDIR="/tmp/hashcat-utils-${UTILS_TAG#v}"
make -C "$UTILS_SRCDIR/src"
mv "$UTILS_SRCDIR/src/"*.bin tools/hashcat-utils

# kwprocessor install (latest release from source)
KWP_TAG=$(wget -qO- https://api.github.com/repos/hashcat/kwprocessor/releases/latest | grep tag_name | cut -d '"' -f4)
wget -q -O /tmp/kwprocessor.tar.gz https://github.com/hashcat/kwprocessor/archive/refs/tags/${KWP_TAG}.tar.gz
tar xzf /tmp/kwprocessor.tar.gz -C /tmp
KWP_SRCDIR="/tmp/kwprocessor-${KWP_TAG#v}"
make -C "$KWP_SRCDIR"
mv "$KWP_SRCDIR/kwp" tools/hashcat-utils/kwprocessor

# Cleanup
rm -rf /tmp/{pack,princeprocessor,hashcat-utils,kwprocessor} \
       {a.out,hashcat,hashcat-utils,kwprocessor,princeprocessor,hcxtools,hcxdumptool}

touch ~/.no_auto_tmux
touch ~/.hushlogin
