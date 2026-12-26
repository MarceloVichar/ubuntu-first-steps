#!/usr/bin/env bash
# =============================================================================
#  ubuntu-first-steps.sh — ambiente de desenvolvimento no Ubuntu
#
#  Testado em: Ubuntu 26.04 LTS.
#  Instala: atualizações do sistema, Git, Zsh + Oh My Zsh (agnoster), NVM + Node
#  LTS, Yarn/pnpm (Corepack), Docker Engine + Compose, VS Code, GitHub CLI e
#  chave SSH cadastrada no GitHub, Claude Code + Desktop com uma conta por
#  empresa, swap em zram, menu de boot no dual boot.
#
#  Uso:
#     ./ubuntu-first-steps.sh
#     GIT_NAME="Fulano" GIT_EMAIL="fulano@x.com" ./ubuntu-first-steps.sh
#     ./ubuntu-first-steps.sh --skip-system   # só reaplica configs do usuário (sem senha)
#     ./ubuntu-first-steps.sh --sudo-sem-senha # libera sudo e pkexec sem senha (PC pessoal)
#     KB_LAYOUT=us KB_MODEL=pc105 ./ubuntu-first-steps.sh   # outro teclado (padrão: br abnt2)
#     CLAUDE_PERFIS="twygo acme" ./ubuntu-first-steps.sh    # empresas com conta própria do Claude
#
#  Nenhuma versão é fixada: Node sempre na LTS vigente, NVM na última release,
#  demais pacotes pelos repositórios oficiais. Pode ser executado várias vezes.
# =============================================================================
set -euo pipefail

GIT_NAME="${GIT_NAME:-MarceloVichar}"
GIT_EMAIL="${GIT_EMAIL:-marcos.marcelo43@gmail.com}"
KB_LAYOUT="${KB_LAYOUT:-br}"      # layout do teclado (br = Português Brasil)
KB_MODEL="${KB_MODEL:-abnt2}"     # modelo físico (abnt2 = teclado brasileiro com Ç)
PROJETOS="${PROJETOS:-$HOME/projects}"   # uma pasta por empresa aqui dentro (projetos pessoais na raiz)
EMPRESAS="${EMPRESAS:-tomei twygo}"      # empresas na conta principal do Claude ou com conta própria
CLAUDE_PERFIS="${CLAUDE_PERFIS:-twygo}"  # empresas com conta própria do Claude (fora da principal)

log()  { printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[aviso]\033[0m %s\n' "$*"; }

# =============================================================================
#  ETAPA DE SISTEMA (root) — chamada pelo próprio script via sudo/pkexec
# =============================================================================
if [[ ${1:-} == --system ]]; then
  TARGET_USER="$2"
  NOPASSWD="${3:-0}"
  export DEBIAN_FRONTEND=noninteractive
  ARCH="$(dpkg --print-architecture)"
  CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"
  install -m 0755 -d /etc/apt/keyrings

  if [[ $NOPASSWD == 1 ]]; then
    log "Sudo sem senha para $TARGET_USER"
    f="/etc/sudoers.d/90-nopasswd-$TARGET_USER"
    printf '# Criado por ubuntu-first-steps: sudo sem senha (PC pessoal). Apague para desfazer.\n%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$TARGET_USER" > "$f.tmp"
    if visudo -cf "$f.tmp" >/dev/null; then install -m 0440 "$f.tmp" "$f"; fi   # só instala se for válido
    rm -f "$f.tmp"
    # pkexec / janelas de administrador do GNOME (polkit) sem senha, só na sessão local ativa
    cat > "/etc/polkit-1/rules.d/49-nopasswd-$TARGET_USER.rules" <<EOF
// Criado por ubuntu-first-steps: ações administrativas sem senha para $TARGET_USER
// (somente na sessão local ativa; via ssh continua pedindo). Apague para desfazer.
polkit.addRule(function(action, subject) {
    if (subject.user == "$TARGET_USER" && subject.local && subject.active) {
        return polkit.Result.YES;
    }
});
EOF
    chmod 644 "/etc/polkit-1/rules.d/49-nopasswd-$TARGET_USER.rules"
  fi

  log "Teclado do sistema: ${4:-br} ${5:-abnt2} (tela de login e console)"
  localectl set-x11-keymap "${4:-br}" "${5:-abnt2}" || warn "localectl falhou"

  log "Tela de login pede senha (sem login automático)"
  # com login automático o chaveiro do GNOME não abre sozinho e cada app pede a senha de novo
  [[ -f /etc/gdm3/custom.conf ]] && sed -i 's/^AutomaticLoginEnable=true/AutomaticLoginEnable=false/' /etc/gdm3/custom.conf

  log "Atualizando o sistema"
  apt-get update -qq
  apt-get full-upgrade -y
  # xdotool/imagemagick: listar e capturar janelas X (XWayland, ex.: Studio no Wine);
  # ydotool: clique e teclado reais no Wayland (o daemon ydotoold só sobe quando um agente precisa)
  # ffmpeg: montar vídeos a partir de quadros capturados (gravação de tela para anúncios)
  # libreoffice-calc-nogui + python3-openpyxl: gerar e recalcular planilhas sem tela (testes de produtos .xlsx)
  # libfuse2t64: AppImages (OpenBot) montam a si mesmos com a libfuse 2
  # adb: agentes controlam o celular Android (mobile-mcp); o servidor adb só sobe quando usado
  # scrcpy: tela dos Androids headless (Redroid, ver redroid/)
  apt-get install -y zsh git curl wget ca-certificates gnupg build-essential \
                     fonts-powerline unzip flatpak xdotool imagemagick ydotool ffmpeg \
                     libreoffice-calc-nogui python3-openpyxl libfuse2t64 adb scrcpy

  # O Ubuntu restringe user namespaces sem privilégio; sem este perfil (o mesmo que vem no
  # AppImage, resources/linux/openbot.apparmor) o sandbox do Electron do OpenBot não sobe.
  # Nunca rodar com --no-sandbox no lugar.
  log "Perfil AppArmor do OpenBot"
  cat > /etc/apparmor.d/openbot <<'EOF'
abi <abi/4.0>,
include <tunables/global>

profile openbot "/{home/*/{Applications,Desktop,Downloads,.local/bin},opt/OpenBot}/OpenBot*.AppImage" flags=(unconfined) {
  userns,
  include if exists <local/openbot>
}
EOF
  apparmor_parser -r /etc/apparmor.d/openbot || warn "perfil AppArmor do OpenBot não carregou"

  # Mesmo motivo para o Obsidian (Electron em AppImage; o .desktop dele vem com --no-sandbox)
  log "Perfil AppArmor do Obsidian"
  cat > /etc/apparmor.d/obsidian <<'EOF'
abi <abi/4.0>,
include <tunables/global>

profile obsidian "/home/*/Applications/Obsidian*.AppImage" flags=(unconfined) {
  userns,
  include if exists <local/obsidian>
}
EOF
  apparmor_parser -r /etc/apparmor.d/obsidian || warn "perfil AppArmor do Obsidian não carregou"

  # Swap comprimido na RAM (zstd), usado antes do /swap.img. Sem ele, um pico (build
  # Android/React Native, muitas abas) cai direto no swap em disco, a pressão de memória passa
  # de 50% e o systemd-oomd mata o app inteiro (aconteceu com o OpenBot com 16 GB de RAM).
  log "Swap em zram"
  apt-get install -y systemd-zram-generator
  cat > /etc/systemd/zram-generator.conf <<'EOF'
# Criado por ubuntu-first-steps: swap comprimido na RAM (zstd), antes do swap em disco
[zram0]
zram-size = min(ram / 2, 8192)
compression-algorithm = zstd
swap-priority = 100
EOF
  # valores recomendados para zram (Fedora/Pop!_OS): swap barato, sem leitura antecipada
  cat > /etc/sysctl.d/99-zram.conf <<'EOF'
# Criado por ubuntu-first-steps: ajustes recomendados para swap em zram
vm.swappiness = 180
vm.page-cluster = 0
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
EOF
  sysctl -q --system
  systemctl daemon-reload
  systemctl start systemd-zram-setup@zram0.service dev-zram0.swap || warn "zram não subiu (reinicie o PC)"

  # Dual boot com Windows: o Windows se coloca em 1º na ordem de boot da UEFI (na instalação
  # e em atualizações grandes) e o PC liga direto nele, sem passar pelo GRUB. Põe o Ubuntu
  # (shim → GRUB) em 1º e mostra o menu por 10 s, com o Windows pré-selecionado.
  # Placas MSI guardam a própria prioridade de boot e desfazem o efibootmgr a cada boot: nelas,
  # é preciso pôr "ubuntu" no Boot Option #1 da BIOS uma vez (README).
  if [[ -d /sys/firmware/efi ]] && win="$(os-prober 2>/dev/null | grep -m1 ':Windows:efi$')"; then
    log "Dual boot: menu do GRUB por 10 s com o Windows pré-selecionado, relógio em hora local"
    ubuntu_boot="$(efibootmgr | grep -m1 -iE '^Boot[0-9A-F]{4}\* ?ubuntu' | cut -c5-8 || true)"
    if [[ -n $ubuntu_boot ]]; then
      others="$(efibootmgr | sed -n 's/^BootOrder: //p' | tr ',' '\n' | grep -vx "$ubuntu_boot" | paste -sd, - || true)"
      efibootmgr -q -o "$ubuntu_boot${others:+,$others}"
    else
      warn "entrada Ubuntu não encontrada no efibootmgr; ordem de boot não alterada"
    fi
    # Entrada própria do Windows, antes do Ubuntu (o os-prober só a põe depois do Ubuntu e com
    # o nome "Windows Boot Manager (on /dev/...)"); os-prober e memtest saem do menu.
    win_dev="${win%%@*}"; win_efi="${win#*@}"; win_efi="${win_efi%%:*}"
    cat > /etc/grub.d/09_windows <<EOF
#!/bin/sh
# Criado por ubuntu-first-steps: Windows como 1ª entrada do menu do GRUB.
exec tail -n +4 "\$0"
menuentry 'Windows' --class windows --class os \$menuentry_id_option 'windows' {
	insmod part_gpt
	insmod fat
	search --no-floppy --fs-uuid --set=root $(blkid -s UUID -o value "$win_dev")
	chainloader $win_efi
}
EOF
    chmod 755 /etc/grub.d/09_windows
    cat > /etc/default/grub.d/90-dual-boot.cfg <<'EOF'
# Criado por ubuntu-first-steps: menu sempre visível, Windows (/etc/grub.d/09_windows) em 1º
# e pré-selecionado. Apague este arquivo e o 09_windows e rode update-grub para desfazer.
GRUB_DISABLE_OS_PROBER=true
GRUB_DISABLE_MEMTEST=true
GRUB_TIMEOUT_STYLE=menu
GRUB_TIMEOUT=10
GRUB_DEFAULT=windows
EOF
    update-grub
    # O Windows lê o relógio da placa-mãe (RTC) como hora local; o Ubuntu grava em UTC, e
    # o Windows abre 3 h adiantado depois de usar o Ubuntu. Faz o Ubuntu usar hora local
    # também (sem horário de verão no Brasil desde 2019, então sem o problema da troca de hora).
    # Sem --adjust-system-clock: ele acertaria o relógio do sistema pelo RTC ainda em UTC (3 h
    # errado); sem ele, a hora certa do sistema é que vai para o RTC.
    if [[ "$(timedatectl show -p LocalRTC --value)" != yes ]]; then
      timedatectl set-local-rtc 1
      # o kernel só passa a gravar hora local no RTC a partir do próximo boot; até lá, a
      # sincronização de 11 em 11 min do chrony grava UTC de novo
      warn "Reinicie e entre no Ubuntu uma vez antes de abrir o Windows (relógio)"
    fi
  fi

  log "Repositório oficial do Docker"
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  rm -f /etc/apt/sources.list.d/docker.list
  cat > /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $CODENAME
Components: stable
Architectures: $ARCH
Signed-By: /etc/apt/keyrings/docker.asc
EOF

  log "Repositório oficial do VS Code"
  curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor --yes -o /usr/share/keyrings/microsoft.gpg
  chmod a+r /usr/share/keyrings/microsoft.gpg
  rm -f /etc/apt/sources.list.d/vscode.list
  cat > /etc/apt/sources.list.d/vscode.sources <<EOF
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: /usr/share/keyrings/microsoft.gpg
EOF
  echo "code code/add-microsoft-repo boolean false" | debconf-set-selections  # não duplicar o repo

  log "Repositório oficial do GitHub CLI"
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /etc/apt/keyrings/githubcli-archive-keyring.gpg
  chmod a+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  rm -f /etc/apt/sources.list.d/github-cli.list
  cat > /etc/apt/sources.list.d/github-cli.sources <<EOF
Types: deb
URIs: https://cli.github.com/packages
Suites: stable
Components: main
Architectures: $ARCH
Signed-By: /etc/apt/keyrings/githubcli-archive-keyring.gpg
EOF

  log "Repositório oficial do Claude Desktop"
  # chave conferida pela impressão digital publicada em code.claude.com/docs/en/desktop-linux
  curl -fsSL https://downloads.claude.ai/claude-desktop/key.asc -o /usr/share/keyrings/claude-desktop-archive-keyring.asc
  if gpg --show-keys --with-colons /usr/share/keyrings/claude-desktop-archive-keyring.asc 2>/dev/null \
       | grep -q '^fpr:.*:31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE:$'; then
    chmod a+r /usr/share/keyrings/claude-desktop-archive-keyring.asc
    # o pacote se registraria em claude-desktop.list; o repo fica só no .sources abaixo
    echo 'CLAUDE_DESKTOP_ADD_REPO="false"' > /etc/default/claude-desktop
    rm -f /etc/apt/sources.list.d/claude-desktop.list
    cat > /etc/apt/sources.list.d/claude-desktop.sources <<EOF
Types: deb
URIs: https://downloads.claude.ai/claude-desktop/apt/stable
Suites: stable
Components: main
Architectures: $ARCH
Signed-By: /usr/share/keyrings/claude-desktop-archive-keyring.asc
EOF
  else
    warn "Chave do Claude Desktop com impressão digital inesperada; repositório não adicionado"
    rm -f /usr/share/keyrings/claude-desktop-archive-keyring.asc /etc/apt/sources.list.d/claude-desktop.sources
  fi

  log "Repositório oficial do mise (versões de terraform, tflint etc. por projeto)"
  install -dm 755 /etc/apt/keyrings
  curl -fsSL https://mise.jdx.dev/gpg-key.pub | gpg --dearmor --yes -o /etc/apt/keyrings/mise-archive-keyring.gpg
  echo "deb [signed-by=/etc/apt/keyrings/mise-archive-keyring.gpg arch=$ARCH] https://mise.jdx.dev/deb stable main" \
    > /etc/apt/sources.list.d/mise.list

  log "Instalando Docker, VS Code, GitHub CLI, Claude Desktop e direnv"
  apt-get update -qq
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin \
                     docker-compose-plugin code gh direnv mise git-crypt
  [[ -f /etc/apt/sources.list.d/claude-desktop.sources ]] && apt-get install -y claude-desktop
  apt-get autoremove -y

  # AWS CLI v2: instalador oficial (não há pacote apt da v2); --update atualiza a instalação
  tmp="$(mktemp -d)"
  if curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip" -o "$tmp/awscli.zip" \
     && unzip -q "$tmp/awscli.zip" -d "$tmp"; then
    "$tmp/aws/install" --update >/dev/null
  else
    warn "AWS CLI: download falhou"
  fi
  rm -rf "$tmp"

  # Docker sob demanda: o daemon só sobe no primeiro comando `docker`,
  # em vez de ficar rodando desde o boot.
  systemctl disable --now docker.service containerd.service >/dev/null 2>&1 || true
  systemctl enable docker.socket >/dev/null 2>&1 || true
  groupadd -f docker
  usermod -aG docker "$TARGET_USER"

  # Redroid (Android em container, ver redroid/): precisa do binder no boot
  echo binder_linux > /etc/modules-load.d/redroid.conf
  echo 'options binder_linux devices="binder,hwbinder,vndbinder"' > /etc/modprobe.d/redroid.conf
  modprobe binder_linux devices="binder,hwbinder,vndbinder" || warn "binder_linux: módulo não carregou"

  log "Zsh como shell padrão de $TARGET_USER"
  usermod -s "$(command -v zsh)" "$TARGET_USER"

  # Blender LTS (snap oficial da Blender Foundation): animação 3D dos vídeos, renderizada por script
  log "Blender LTS"
  BLENDER_LTS="$(snap info blender 2>/dev/null | awk '$1 ~ /lts\/stable:$/ {sub(/:$/,"",$1); print $1}' | sort -V | tail -1)"
  if [[ -n $BLENDER_LTS ]]; then
    if snap list blender >/dev/null 2>&1; then
      snap refresh blender --channel="$BLENDER_LTS" || warn "snap refresh blender falhou"
    else
      snap install blender --channel="$BLENDER_LTS" --classic || warn "instalação do Blender falhou"
    fi
  else
    warn "canal LTS do Blender não encontrado no snap"
  fi

  log "Atualizando snaps"
  snap refresh || warn "snap refresh falhou (tente de novo mais tarde)"
  exit 0
fi

# =============================================================================
#  ETAPA DO USUÁRIO
# =============================================================================
[[ $EUID -eq 0 ]] && { echo "Rode como usuário normal (sem sudo); o script pede a senha quando precisar." >&2; exit 1; }

SKIP_SYSTEM=0; NOPASSWD=0
for arg in "$@"; do
  case "$arg" in
    --skip-system)    SKIP_SYSTEM=1 ;;
    --sudo-sem-senha) NOPASSWD=1 ;;
    -h|--help)        sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "Opção desconhecida: $arg" >&2; exit 1 ;;
  esac
done

SELF="$(readlink -f "$0")"
if (( SKIP_SYSTEM )); then
  log "Pulando etapa de sistema (--skip-system)"
else
  log "Etapa de sistema (pede sua senha uma vez, se o sudo exigir)"
  if sudo -n true 2>/dev/null || [[ -t 0 ]]; then sudo bash "$SELF" --system "$USER" "$NOPASSWD" "$KB_LAYOUT" "$KB_MODEL"
  else pkexec bash "$SELF" --system "$USER" "$NOPASSWD" "$KB_LAYOUT" "$KB_MODEL"; fi   # sem terminal: janela gráfica de senha
fi

# -------------------------------------------------------------------- Teclado
log "Teclado da sessão: $KB_LAYOUT"
gsettings set org.gnome.desktop.input-sources sources "[('xkb', '$KB_LAYOUT')]"

# ------------------------------------------------------------- Chaveiro GNOME
# "login" é o chaveiro que a senha da tela de login destrava; senhas novas dos apps vão para ele
log "Chaveiro padrão: login"
mkdir -p "$HOME/.local/share/keyrings"
echo login > "$HOME/.local/share/keyrings/default"
chmod 600 "$HOME/.local/share/keyrings/default"

# ------------------------------------------------------------------------ Git
log "Configurando Git ($GIT_NAME <$GIT_EMAIL>)"
git config --global user.name  "$GIT_NAME"
git config --global user.email "$GIT_EMAIL"
git config --global init.defaultBranch main
git config --global pull.rebase false
git config --global core.editor "code --wait"

# ------------------------------------------------------------------- SSH key
KEY="$HOME/.ssh/id_ed25519"
if [[ ! -f $KEY ]]; then
  log "Gerando chave SSH ed25519"
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  ssh-keygen -t ed25519 -C "$GIT_EMAIL" -f "$KEY" -N "" -q
fi
# chave do servidor do GitHub, para o primeiro `git clone` não perguntar
ssh-keygen -F github.com >/dev/null 2>&1 || ssh-keyscan -t ed25519 github.com >> "$HOME/.ssh/known_hosts" 2>/dev/null

# ------------------------------------------------------------- Oh My Zsh
if [[ ! -d $HOME/.oh-my-zsh ]]; then
  log "Instalando Oh My Zsh"
  RUNZSH=no CHSH=no KEEP_ZSHRC=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi
ZC="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
for p in zsh-autosuggestions zsh-syntax-highlighting; do
  [[ -d $ZC/plugins/$p ]] || git clone -q --depth=1 "https://github.com/zsh-users/$p" "$ZC/plugins/$p"
done

log "Configurando ~/.zshrc (agnoster + plugins)"
sed -i 's/^ZSH_THEME=.*/ZSH_THEME="agnoster"/' "$HOME/.zshrc"
sed -i 's/^plugins=(.*)/plugins=(git docker docker-compose nvm npm gh zsh-autosuggestions zsh-syntax-highlighting)/' "$HOME/.zshrc"
# bloco gerenciado: removido e reinserido a cada execução (atualiza sem duplicar);
# precisa vir antes do `source $ZSH/oh-my-zsh.sh`
sed -i '/^# --- ubuntu-first-steps ---$/,/^# --------------------------$/d' "$HOME/.zshrc"
block="$(cat <<'ZSHRC'
# --- ubuntu-first-steps ---
# ~/.local/bin (claude, pipx, etc.): o bash põe no PATH pelo .bashrc/.profile, o zsh não lê esses arquivos
typeset -U path PATH
path=("$HOME/.local/bin" "$HOME/bin" $path)
DEFAULT_USER="$USER"                   # agnoster: esconde usuario@maquina no prompt
zstyle ':omz:plugins:nvm' lazy yes     # NVM só carrega ao usar node/npm/yarn (terminal abre rápido)
zstyle ':omz:update' mode reminder     # avisa quando houver update do Oh My Zsh
command -v direnv >/dev/null && eval "$(direnv hook zsh)"   # .envrc por pasta (conta do Claude por empresa)
# --------------------------
ZSHRC
)"
awk -v b="$block" '/^source \$ZSH\/oh-my-zsh.sh/{print b "\n"} 1' "$HOME/.zshrc" > "$HOME/.zshrc.tmp" \
  && mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"

# Shell de login em zsh (ssh, TTY) não carrega /etc/profile nem ~/.profile:
# carrega os dois em modo sh, igual ao bash (locale, ç, snap, ~/.local/bin...)
if ! grep -q "ubuntu-first-steps" "$HOME/.zprofile" 2>/dev/null; then
  cat >> "$HOME/.zprofile" <<'ZPROFILE'
# ubuntu-first-steps: mesmo ambiente de login do bash
[[ -r /etc/profile ]] && emulate sh -c '. /etc/profile'
[[ -r ~/.profile ]] && emulate sh -c '. ~/.profile'
ZPROFILE
fi

# Variáveis de ambiente pessoais: ~/.env (chmod 600), carregado pelo ~/.zshenv,
# que o zsh lê em TODA execução (terminal, scripts, comandos não interativos, Claude Code)
if [[ ! -f $HOME/.env ]]; then
  cat > "$HOME/.env" <<'ENVFILE'
# Variáveis de ambiente pessoais (carregadas por todo zsh via ~/.zshenv).
# Formato: NOME=valor   (uma por linha; use aspas se tiver espaços)
# Exemplo:
# OPENAI_API_KEY=sk-...
# DATABASE_URL="postgres://user:pass@localhost:5432/db"
ENVFILE
fi
chmod 600 "$HOME/.env"
if ! grep -q "ubuntu-first-steps" "$HOME/.zshenv" 2>/dev/null; then
  cat >> "$HOME/.zshenv" <<'ZSHENV'
# ubuntu-first-steps: variáveis pessoais (export automático de tudo em ~/.env)
[[ -r ~/.env ]] && { set -a; source ~/.env; set +a; }
ZSHENV
fi
# Claude Desktop em perfil (claude-desktop-perfil) troca o XDG_CONFIG_HOME para separar a
# conta; shells e comandos que ele abre voltam ao ~/.config normal (gh, git, VS Code...)
# mise por shims no PATH (sem hook no prompt): terraform e tflint globais; cada projeto
# fixa a própria versão (.terraform-version / mise.toml)
if ! grep -q "mise/shims" "$HOME/.zshenv" 2>/dev/null; then
  cat >> "$HOME/.zshenv" <<'ZSHENV'
# ubuntu-first-steps: ferramentas do mise (terraform, tflint) por shims, sem hook no prompt
export PATH="$HOME/.local/share/mise/shims:$PATH"
ZSHENV
fi
command -v mise >/dev/null && mise use -g -q terraform@latest tflint@latest >/dev/null 2>&1 || true
if ! grep -q "CLAUDE_DESKTOP_PERFIL" "$HOME/.zshenv" 2>/dev/null; then
  cat >> "$HOME/.zshenv" <<'ZSHENV'
# ubuntu-first-steps: dentro de um perfil do Claude Desktop, ~/.config continua sendo o normal
[[ -n $CLAUDE_DESKTOP_PERFIL ]] && export XDG_CONFIG_HOME="$HOME/.config"
ZSHENV
fi

# Sessão gráfica: apps abertos pelo Dock/menu (VS Code etc.) também enxergam ~/.local/bin
mkdir -p "$HOME/.config/environment.d"
echo 'PATH=$HOME/.local/bin:$HOME/bin:${PATH}' > "$HOME/.config/environment.d/10-local-bin.conf"

# ---------------------------------------------------- fonte do terminal
# Os símbolos do agnoster precisam de uma fonte com glifos Powerline embutidos;
# o fallback do fonts-powerline sai desalinhado. MesloLGS NF = Menlo (fonte do
# Terminal do macOS) com os glifos.
log "Instalando fonte MesloLGS NF (terminal)"
FONT_DIR="$HOME/.local/share/fonts/MesloLGS-NF"
mkdir -p "$FONT_DIR"
for f in Regular Bold Italic "Bold Italic"; do
  [[ -s "$FONT_DIR/MesloLGS NF $f.ttf" ]] || curl -fsSL -o "$FONT_DIR/MesloLGS NF $f.ttf" \
    "https://raw.githubusercontent.com/romkatv/powerlevel10k-media/145eb9fbc2f42ee408dacd9b22d8e6e0e553f83d/MesloLGS%20NF%20${f// /%20}.ttf"
done
fc-cache -f "$FONT_DIR" >/dev/null
# fonte monoespaçada do sistema (o terminal Ptyxis usa ela por padrão)
gsettings set org.gnome.desktop.interface monospace-font-name "MesloLGS NF 11"
gsettings set org.gnome.Ptyxis use-system-font true 2>/dev/null || true
# Copiar/colar sem Shift no terminal. Seguro: o Ptyxis desativa "copiar" quando não
# há seleção, então Ctrl+C sem nada selecionado continua interrompendo o programa.
gsettings set org.gnome.Ptyxis.Shortcuts copy-clipboard  '<ctrl>c' 2>/dev/null || true
gsettings set org.gnome.Ptyxis.Shortcuts paste-clipboard '<ctrl>v' 2>/dev/null || true
# terminal integrado do VS Code
VSC="$HOME/.config/Code/User/settings.json"
mkdir -p "$(dirname "$VSC")"; [[ -s $VSC ]] || echo '{}' > "$VSC"
python3 - "$VSC" <<'PY' || warn "Não consegui editar $VSC (tem comentários?); defina terminal.integrated.fontFamily manualmente"
import json, sys
p = sys.argv[1]
s = json.load(open(p))
s["terminal.integrated.fontFamily"] = "MesloLGS NF"
json.dump(s, open(p, "w"), indent=4)
PY
# terminal do VS Code: Ctrl+C copia só com seleção (senão interrompe), Ctrl+V cola
VSK="$HOME/.config/Code/User/keybindings.json"
[[ -s $VSK ]] || echo '[]' > "$VSK"
python3 - "$VSK" <<'PY' || warn "Não consegui editar $VSK (tem comentários?)"
import json, sys
p = sys.argv[1]
kb = json.load(open(p))
want = [
    {"key": "ctrl+c", "command": "workbench.action.terminal.copySelection",
     "when": "terminalFocus && terminalTextSelected"},
    {"key": "ctrl+v", "command": "workbench.action.terminal.paste", "when": "terminalFocus"},
]
for w in want:
    if w not in kb:
        kb.append(w)
json.dump(kb, open(p, "w"), indent=4)
PY

# ----------------------------------------------------------------- NVM + Node
export NVM_DIR="$HOME/.nvm"
# última tag estável via git (a API do GitHub limita 60 consultas/hora sem login)
NVM_TAG="$(git ls-remote --tags --refs --sort=-v:refname https://github.com/nvm-sh/nvm 'v*' 2>/dev/null | head -1 | sed 's#.*/##' || true)"
NVM_TAG="${NVM_TAG:-master}"
log "Instalando/atualizando NVM ($NVM_TAG)"
curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_TAG/install.sh" | PROFILE=/dev/null bash >/dev/null
# shellcheck disable=SC1091
. "$NVM_DIR/nvm.sh"

log "Instalando Node.js LTS"
set +u
nvm install --lts --latest-npm
nvm alias default 'lts/*'
nvm use default >/dev/null
set -u
echo "Node $(node -v) / npm $(npm -v)"

log "Habilitando Yarn e pnpm via Corepack"
npm install -g corepack@latest >/dev/null
corepack enable
COREPACK_ENABLE_DOWNLOAD_PROMPT=0 yarn --version >/dev/null && echo "Yarn $(COREPACK_ENABLE_DOWNLOAD_PROMPT=0 yarn --version)"

# ----------------------------------------------------------- Claude Code + omp
log "Claude Code e omp (oh-my-pi)"
export PATH="$HOME/.local/bin:$PATH"
command -v claude >/dev/null || curl -fsSL https://claude.ai/install.sh | bash </dev/null
command -v omp    >/dev/null || curl -fsSL https://omp.sh/install | sh </dev/null
# Instruções globais compartilhadas: um único arquivo lido pelos dois agentes.
# Não sobrescreve se já existir (preserva edições locais).
REPO_DIR="$(dirname "$SELF")"
mkdir -p "$HOME/.claude" "$HOME/.omp/agent"
[[ -f $HOME/.claude/CLAUDE.md ]] || cp "$REPO_DIR/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
ln -sfn "$HOME/.claude/CLAUDE.md" "$HOME/.omp/agent/AGENTS.md"   # omp lê ~/.omp/agent/AGENTS.md
if command -v omp >/dev/null; then
  omp config set skills.enableClaudeUser true   >/dev/null   # skills de ~/.claude/skills
  omp config set commands.enableClaudeUser true >/dev/null   # comandos de ~/.claude/commands
  omp config set tools.approvalMode yolo        >/dev/null   # sem pedir aprovação a cada comando
  omp config set modelRoles.default anthropic/claude-opus-5-5 >/dev/null 2>&1 || true
  # navegador do omp usa o Chrome do dia a dia (perfil, logins) via extensão relay;
  # carregar a extensão no Chrome é manual (ver README)
  omp browser-relay install >/dev/null
  omp config set browser.relay true             >/dev/null
  omp token anthropic >/dev/null 2>&1 || warn "omp sem login na Anthropic: rode 'omp login' uma vez"
fi
command -v claude >/dev/null && { claude --version >/dev/null 2>&1 || true; }

# ------------------------------------------------ Claude: uma conta por empresa
# Conta principal (projetos pessoais e empresas fora de CLAUDE_PERFIS): ~/.claude no CLI e o
# Claude Desktop normal. Cada empresa de CLAUDE_PERFIS tem conta própria: o CLI usa
# ~/.claude-<empresa> dentro de $PROJETOS/<empresa> (direnv) e o Desktop abre numa instância
# separada ("Claude (<empresa>)" no menu), gravando o histórico na mesma pasta do CLI.
log "Claude: pastas por empresa ($EMPRESAS) e contas próprias ($CLAUDE_PERFIS)"
mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
ln -sfn "$REPO_DIR/claude/claude-desktop-perfil" "$HOME/.local/bin/claude-desktop-perfil"
for e in $EMPRESAS $CLAUDE_PERFIS; do mkdir -p "$PROJETOS/$e"; done
for p in $CLAUDE_PERFIS; do
  if [[ ! -f $PROJETOS/$p/.envrc ]]; then
    cat > "$PROJETOS/$p/.envrc" <<EOF
# ubuntu-first-steps: conta do Claude da $p nesta pasta e abaixo (login próprio, histórico próprio)
export CLAUDE_CONFIG_DIR="\$HOME/.claude-$p"
EOF
  fi
  command -v direnv >/dev/null && direnv allow "$PROJETOS/$p"
  cat > "$HOME/.local/share/applications/claude-$p.desktop" <<EOF
[Desktop Entry]
Name=Claude ($p)
Comment=Claude Desktop na conta da $p
Exec=$HOME/.local/bin/claude-desktop-perfil $p %U
Icon=claude-desktop
Type=Application
StartupNotify=true
Categories=Utility;Development;
EOF
done
update-desktop-database -q "$HOME/.local/share/applications" 2>/dev/null || true

# ---------------------------------- Claude: rtk + plugins em todos os perfis
# rtk (rtk-ai/rtk): hook PreToolUse que comprime a saída dos comandos (.deb do release oficial,
# conferido pelo checksums.txt). Plugins (escopo user, se atualizam sozinhos): caveman (respostas
# curtas), ponytail (menos código) e as skills do Matt Pocock. Vale para ~/.claude (conta principal
# e Claude Desktop normal) e ~/.claude-<perfil> (CLI na pasta da empresa e "Claude (<perfil>)").
log "Claude: rtk, caveman, ponytail e skills do Matt Pocock em todos os perfis"
if ! command -v rtk >/dev/null; then
  tmp="$(mktemp -d)"
  tag="$(gh release view -R rtk-ai/rtk --json tagName -q .tagName)"
  deb="rtk_${tag#v}-1_amd64.deb"
  if gh release download "$tag" -R rtk-ai/rtk -p "$deb" -p checksums.txt -D "$tmp" \
     && (cd "$tmp" && grep " $deb\$" checksums.txt | sha256sum -c --quiet -); then
    sudo apt-get install -y "$tmp/$deb" >/dev/null
  else
    warn "rtk: download ou checksum falhou; não instalado"
  fi
  rm -rf "$tmp"
fi
CLAUDE_PLUGINS="caveman@caveman ponytail@ponytail mattpocock-skills@claude-plugins-official"
for cfg in "$HOME/.claude" $(for p in $CLAUDE_PERFIS; do echo "$HOME/.claude-$p"; done); do
  mkdir -p "$cfg"
  command -v rtk >/dev/null && CLAUDE_CONFIG_DIR="$cfg" rtk init -g --auto-patch </dev/null >/dev/null 2>&1
  command -v claude >/dev/null || continue
  export CLAUDE_CONFIG_DIR="$cfg"
  claude plugin marketplace add JuliusBrussee/caveman   >/dev/null 2>&1 || true
  claude plugin marketplace add DietrichGebert/ponytail >/dev/null 2>&1 || true
  claude plugin marketplace update claude-plugins-official >/dev/null 2>&1 || true
  for pl in $CLAUDE_PLUGINS; do
    claude plugin list 2>/dev/null | grep -q "❯ $pl\$" || claude plugin install "$pl" --scope user >/dev/null 2>&1 \
      || warn "Plugin $pl não instalado em $cfg"
  done
  unset CLAUDE_CONFIG_DIR
done

# ------------------------------------------------------------------- OpenBot
# Workspace multiagente (Codex, Claude, Grok...). AppImage em ~/Applications: o próprio app
# se atualiza pelo GitHub e regrava o atalho do menu a cada abertura.
log "OpenBot"
OPENBOT="$HOME/Applications/OpenBot.AppImage"
if [[ ! -x $OPENBOT ]]; then
  OB_URL=https://github.com/nightly-labs/openbot/releases/latest/download
  OB_YML=latest-linux.yml; [[ $(uname -m) == aarch64 ]] && OB_YML=latest-linux-arm64.yml
  if OB_META="$(curl -fsSL "$OB_URL/$OB_YML")"; then
    mkdir -p "$HOME/Applications"
    curl -fL --progress-bar -o "$OPENBOT.part" "$OB_URL/$(awk '/^path:/{print $2}' <<<"$OB_META")" || true
    # confere com o sha512 publicado na release (mesmo formato do electron-updater: base64)
    if [[ -f $OPENBOT.part && "$(openssl dgst -sha512 -binary "$OPENBOT.part" | base64 -w0)" == "$(awk '/^sha512:/{print $2}' <<<"$OB_META")" ]]; then
      chmod +x "$OPENBOT.part" && mv "$OPENBOT.part" "$OPENBOT"
    else
      rm -f "$OPENBOT.part"; warn "OpenBot: download falhou ou checksum não confere"
    fi
  else
    warn "OpenBot: não consegui ler a última release"
  fi
fi
# atalho no menu já agora, igual ao que o app grava na 1ª abertura
if [[ -x $OPENBOT && ! -f $HOME/.local/share/applications/openbot.desktop ]]; then
  mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons"
  OB_TMP="$(mktemp -d)"
  (cd "$OB_TMP" && "$OPENBOT" --appimage-extract 'usr/share/icons/hicolor/*/apps/openbot.png' >/dev/null) \
    && convert "$OB_TMP"/squashfs-root/usr/share/icons/hicolor/*/apps/openbot.png -resize 256x256 "$HOME/.local/share/icons/openbot.png"
  rm -rf "$OB_TMP"
  cat > "$HOME/.local/share/applications/openbot.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=OpenBot
Comment=A local-first multi-agent desktop workspace.
Exec="$OPENBOT" %U
Icon=$HOME/.local/share/icons/openbot.png
Terminal=false
Categories=Development;
StartupWMClass=openbot
MimeType=x-scheme-handler/openbot;
EOF
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  xdg-mime default openbot.desktop x-scheme-handler/openbot
fi

# ------------------------------------------------------------------- Obsidian
# Notas em Markdown (segundo cérebro). AppImage oficial em ~/Applications; o app atualiza o
# próprio conteúdo sozinho, o AppImage só precisa ser trocado em versões grandes do instalador.
log "Obsidian"
OBSIDIAN="$HOME/Applications/Obsidian.AppImage"
if [[ ! -x $OBSIDIAN ]]; then
  OBS_RE='^Obsidian-[0-9.]+\.AppImage$'; [[ $(uname -m) == aarch64 ]] && OBS_RE='^Obsidian-[0-9.]+-arm64\.AppImage$'
  if OBS_ASSET="$(curl -fsSL https://api.github.com/repos/obsidianmd/obsidian-releases/releases/latest \
        | jq -er --arg re "$OBS_RE" '.assets[] | select(.name|test($re)) | "\(.browser_download_url) \(.digest)"')"; then
    read -r OBS_URL OBS_SHA <<<"$OBS_ASSET"
    mkdir -p "$HOME/Applications"
    curl -fL --progress-bar -o "$OBSIDIAN.part" "$OBS_URL" || true
    # confere com o sha256 que o GitHub publica para o arquivo da release
    if [[ -f $OBSIDIAN.part && "sha256:$(sha256sum "$OBSIDIAN.part" | cut -d' ' -f1)" == "$OBS_SHA" ]]; then
      chmod +x "$OBSIDIAN.part" && mv "$OBSIDIAN.part" "$OBSIDIAN"
    else
      rm -f "$OBSIDIAN.part"; warn "Obsidian: download falhou ou checksum não confere"
    fi
  else
    warn "Obsidian: não consegui ler a última release"
  fi
fi
if [[ -x $OBSIDIAN && ! -f $HOME/.local/share/applications/obsidian.desktop ]]; then
  mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons"
  OBS_TMP="$(mktemp -d)"
  (cd "$OBS_TMP" && "$OBSIDIAN" --appimage-extract 'usr/share/icons/hicolor/256x256/apps/obsidian.png' >/dev/null) \
    && cp "$OBS_TMP"/squashfs-root/usr/share/icons/hicolor/256x256/apps/obsidian.png "$HOME/.local/share/icons/obsidian.png"
  rm -rf "$OBS_TMP"
  # igual ao .desktop do AppImage, sem --no-sandbox (o perfil AppArmor acima libera o sandbox)
  cat > "$HOME/.local/share/applications/obsidian.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Obsidian
Comment=Notas em Markdown
Exec="$OBSIDIAN" %U
Icon=$HOME/.local/share/icons/obsidian.png
Terminal=false
Categories=Office;
StartupWMClass=md.obsidian.Obsidian
MimeType=text/markdown;application/x-obsidian-canvas;application/x-obsidian-base;x-scheme-handler/obsidian;
EOF
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  xdg-mime default obsidian.desktop x-scheme-handler/obsidian
fi

# Gradle: em ~/.gradle/gradle.properties vale para todo build local e ganha do gradle.properties
# do projeto. React Native compila o C++ só para o emulador (x86_64) em vez das 4 arquiteturas:
# com as 4, o build abre dezenas de clang++ e esgota a RAM. `expo run:android` com celular
# conectado passa a arquitetura via -P e ignora isto; builds da EAS rodam na nuvem.
mkdir -p "$HOME/.gradle"
if ! grep -q '^reactNativeArchitectures=' "$HOME/.gradle/gradle.properties" 2>/dev/null; then
  cat >> "$HOME/.gradle/gradle.properties" <<'EOF'
# ubuntu-first-steps: React Native só para o emulador (x86_64). APK local para celular:
# ./gradlew assembleRelease -PreactNativeArchitectures=arm64-v8a
reactNativeArchitectures=x86_64
EOF
fi

# ------------------------------------------------- Desenvolvimento Roblox
# Roblox Studio não tem versão Linux: roda via Vinegar (Wine) em flatpak, no
# escopo do usuário. O Studio é baixado pelo próprio Vinegar na 1ª abertura.
log "Vinegar (Roblox Studio) e Rokit (rojo, lune, selene, stylua, luau-lsp por projeto)"
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user -y --noninteractive flathub org.vinegarhq.Vinegar >/dev/null \
  || warn "Vinegar não instalou (rode de novo mais tarde)"
# Os apps flatpak só entram no menu depois de um logout/login (o XDG_DATA_DIRS da sessão
# ainda não tem as pastas do flatpak). Links em ~/.local/share deixam o Vinegar visível já;
# depois do próximo login o GNOME usa o mesmo arquivo, sem duplicar o atalho.
FP_EXPORTS="$HOME/.local/share/flatpak/exports/share"
if [[ -f $FP_EXPORTS/applications/org.vinegarhq.Vinegar.desktop ]]; then
  mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps"
  ln -sfn "$FP_EXPORTS/applications/org.vinegarhq.Vinegar.desktop" "$HOME/.local/share/applications/"
  for icon in "$FP_EXPORTS"/icons/hicolor/scalable/apps/org.vinegarhq.Vinegar*.svg; do
    [[ -e $icon ]] && ln -sfn "$icon" "$HOME/.local/share/icons/hicolor/scalable/apps/"
  done
fi
# Rokit instala as ferramentas listadas no rokit.toml de cada projeto (`rokit install`)
# e põe ~/.rokit/bin no PATH (via ~/.rokit/env, carregado por .zshenv/.profile/.bashrc)
[[ -x $HOME/.rokit/bin/rokit ]] \
  || curl -fsSL https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash >/dev/null
# O pacote ydotool liga um serviço de usuário para todos no login (via /etc); mascarar é o
# único jeito de desligar só para este usuário. O daemon sobe à mão quando um agente precisa.
systemctl --user mask ydotool.service >/dev/null 2>&1 || true

# ---------------------------------------------------------------- GitHub CLI
log "Conectando ao GitHub"
# Em instalação nova o chaveiro "Login" do GNOME só passa a existir depois do
# primeiro logout/login; o token gravado antes disso fica em outro chaveiro e o
# gh deixa de achá-lo. Se for o caso, regrava o mesmo token (sem novo login).
gh_restore_token() {
  python3 -I - <<'PY' 2>/dev/null
import gi, subprocess
gi.require_version('Secret', '1')
from gi.repository import Secret
svc = Secret.Service.get_sync(Secret.ServiceFlags.OPEN_SESSION | Secret.ServiceFlags.LOAD_COLLECTIONS)
for col in svc.get_collections():
    col.load_items_sync()
    for it in col.get_items():
        a = it.get_attributes()
        if a.get('service') == 'gh:github.com' and a.get('username'):
            it.load_secret_sync()
            subprocess.run(['gh', 'auth', 'login', '-h', 'github.com', '-p', 'ssh', '--with-token'],
                           input=it.get_secret().get_text() + '\n', text=True, check=True)
            raise SystemExit(0)
raise SystemExit(1)
PY
}
if gh auth status -h github.com >/dev/null 2>&1 || { gh_restore_token && gh auth status -h github.com >/dev/null 2>&1; }; then
  echo "Já autenticado no GitHub."
else
  echo "Vai abrir o navegador: confirme o código mostrado abaixo em github.com/login/device"
  gh auth login -h github.com -p ssh -w --skip-ssh-key -s admin:public_key
fi
if gh ssh-key list 2>/dev/null | grep -q "$(awk '{print $2}' "$KEY.pub")"; then
  echo "Chave SSH já cadastrada no GitHub."
else
  gh ssh-key add "$KEY.pub" -t "$(hostname) ($(date +%Y-%m-%d))"
fi

# ---------------------------------------------------------------- verificação
# lê do sistema (getent), não da sessão atual: shell e grupo só valem no próximo login
log "Verificação final"
ok()   { printf '  \033[1;32m✔\033[0m %s\n' "$*"; }
fail() { printf '  \033[1;31m✘\033[0m %s\n' "$*"; }
[[ "$(getent passwd "$USER" | cut -d: -f7)" == */zsh ]] && ok "Zsh é o shell padrão" || fail "Zsh NÃO é o shell padrão"
id -nG "$USER" | grep -qw docker && ok "Usuário no grupo docker" || fail "Usuário NÃO está no grupo docker"
systemctl is-enabled -q docker.socket && ok "Docker sob demanda (docker.socket)" || fail "docker.socket desativado"
sshout="$(ssh -T -o BatchMode=yes git@github.com 2>&1 || true)"   # ssh -T sempre sai com código 1
[[ $sshout == *"successfully authenticated"* ]] && ok "SSH com GitHub" || fail "SSH com GitHub: $sshout"
gh auth status -h github.com >/dev/null 2>&1 && ok "GitHub CLI autenticado" || fail "GitHub CLI não autenticado"
[[ -L $HOME/.omp/agent/AGENTS.md && -f $HOME/.claude/CLAUDE.md ]] && ok "omp e Claude Code com as mesmas instruções globais (~/.claude/CLAUDE.md)" || fail "Instruções globais do omp/Claude não configuradas"
command -v claude-desktop >/dev/null && ok "Claude Desktop $(dpkg-query -W -f '${Version}' claude-desktop)" || fail "Claude Desktop não instalado"
for p in $CLAUDE_PERFIS; do
  pd="$(cd "$PROJETOS/$p" && direnv exec . printenv CLAUDE_CONFIG_DIR 2>/dev/null || true)"
  [[ $pd == "$HOME/.claude-$p" && -f $HOME/.local/share/applications/claude-$p.desktop ]] \
    && ok "Conta do Claude da $p: CLI em $PROJETOS/$p e menu \"Claude ($p)\"" \
    || fail "Perfil do Claude da $p incompleto (direnv: '${pd:-vazio}')"
done
command -v blender >/dev/null && ok "$(blender --version 2>/dev/null | head -1)" || fail "Blender não instalado"
ok "Node $(node -v), npm $(npm -v), Docker $(docker --version | awk '{print $3}' | tr -d ,), VS Code $(code --version | head -1)"

log "Pronto!"
echo "Faça logout/login (ou reinicie) para valer o Zsh como padrão e o grupo docker."
