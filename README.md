# ubuntu-first-steps

Script que prepara um Ubuntu novo para desenvolvimento, de forma não interativa e idempotente (pode rodar várias vezes). Testado no **Ubuntu 26.04 LTS**.

**Nenhuma versão é fixada**: o Node é sempre a LTS vigente, o NVM a última release, e o resto vem dos repositórios oficiais de cada projeto.

## O que instala e configura

| Ferramenta | Como | Observações |
|---|---|---|
| Atualizações do sistema | `apt full-upgrade` + `snap refresh` | |
| Base | `zsh git curl wget build-essential fonts-powerline unzip` | `fonts-powerline` dá os símbolos do agnoster |
| **Git** | `user.name`, `user.email`, branch padrão `main`, editor VS Code | |
| **Chave SSH** | `ed25519` (substitui a antiga RSA 4096), sem senha | `github.com` já fica nos `known_hosts` |
| **GitHub CLI** (`gh`) | repo oficial `cli.github.com` | Login pelo navegador; **a chave SSH é cadastrada no GitHub automaticamente** |
| **Zsh** | definido como shell padrão com `usermod -s` (como root) | Corrige o `chsh` do script antigo, que pedia senha e falhava |
| **Oh My Zsh** | modo `--unattended` | Corrige o instalador que abria um zsh e travava o script |
| Tema **agnoster** | `DEFAULT_USER` definido | Esconde `usuario@maquina` no prompt |
| Fonte **MesloLGS NF** | `~/.local/share/fonts`, definida como fonte monoespaçada do sistema e no terminal do VS Code | Derivada da Menlo (fonte do Terminal do macOS), com os símbolos do agnoster embutidos |
| **Copiar/colar sem Shift** | Terminal (Ptyxis) e terminal do VS Code: `Ctrl+C` / `Ctrl+V` | `Ctrl+C` só copia se houver seleção; sem seleção, continua interrompendo o programa |
| PATH no zsh | `~/.local/bin` no `.zshrc`; `.zprofile` carrega `/etc/profile` e `~/.profile`; `~/.config/environment.d` para a sessão gráfica | Sem isso, o `claude` e outras ferramentas instaladas em `~/.local/bin` não aparecem no zsh |
| **Variáveis de ambiente** | `~/.env` (chmod 600), carregado pelo `~/.zshenv` | Lido por todo zsh: terminal, scripts, comandos não interativos e Claude Code |
| **Teclado** | `br` / `abnt2` na sessão (gsettings), na tela de login e no console (`localectl`) | Mude com `KB_LAYOUT` / `KB_MODEL` |
| **Login com senha** | `AutomaticLoginEnable=false` no GDM; chaveiro padrão = `login` | A senha da tela de login destrava o chaveiro do GNOME, então os apps (Chrome, VS Code etc.) não pedem senha de novo |
| Plugins | `git docker docker-compose nvm npm gh zsh-autosuggestions zsh-syntax-highlighting` | |
| **NVM** | última tag estável, via `git ls-remote` (sem limite da API) | Carregado sob demanda: o terminal abre rápido |
| **Node.js** | `nvm install --lts` + npm mais recente | `default -> lts/*` |
| **Yarn / pnpm** | Corepack | Respeita o campo `packageManager` de cada projeto |
| **Docker Engine + Compose v2** | repo oficial `download.docker.com` | Usuário adicionado ao grupo `docker`. Daemon **sob demanda** (`docker.socket`) |
| **VS Code** | repo oficial da Microsoft | |
| **Claude Code** e **omp** (oh-my-pi) | instaladores oficiais (`claude.ai/install.sh`, `omp.sh/install`), se faltarem | Instruções globais compartilhadas, skills do Claude no omp, modo sem aprovações. O navegador do omp usa o seu Chrome (perfil e logins) via relay; passo manual único: em `chrome://extensions`, ative o Modo do desenvolvedor, clique em "Carregar sem compactação" e escolha `~/.omp/browser-relay/extension` |
| **Claude Desktop** | repo apt oficial `downloads.claude.ai` (chave conferida pela impressão digital), formato `.sources` | Beta no Linux. Uma instância por conta: ver [Claude: uma conta por empresa](#claude-uma-conta-por-empresa) |
| **direnv** | apt, hook no `~/.zshrc` | Variáveis por pasta (`.envrc`); usado para trocar a conta do Claude por empresa |
| **AWS CLI v2** | instalador oficial (`awscli.amazonaws.com`), atualizado a cada execução | |
| **mise** e **git-crypt** | repo apt oficial do mise; git-crypt do Ubuntu | mise entra no PATH por shims (`~/.zshenv`, sem hook no prompt), com `terraform` e `tflint` globais; cada projeto fixa a sua versão |
| **OpenBot** | AppImage da última release em `~/Applications/OpenBot.AppImage` (sha512 conferido), `libfuse2t64` e perfil AppArmor `/etc/apparmor.d/openbot` | Workspace multiagente (Codex, Claude, Grok); se atualiza sozinho. O perfil deixa o sandbox do Electron funcionar sem `--no-sandbox` |
| **Obsidian** | AppImage oficial da última release em `~/Applications/Obsidian.AppImage` (sha256 do GitHub conferido), atalho no menu, `obsidian://` registrado e perfil AppArmor `/etc/apparmor.d/obsidian` | Notas em Markdown (segundo cérebro). Atalho sem o `--no-sandbox` que vem no AppImage |
| **Vinegar** (Roblox Studio) | flatpak do Flathub, escopo do usuário (`org.vinegarhq.Vinegar`) | O Studio não tem versão Linux; o Vinegar roda via Wine e baixa o Studio na 1ª abertura |
| **Rokit** | instalador oficial (`rojo-rbx/rokit`), se faltar | Gerencia rojo, lune, selene, stylua e luau-lsp por projeto (`rokit install` lê o `rokit.toml`) |
| **xdotool, ImageMagick, ydotool** | apt | Para agentes (omp/Claude) enxergarem e clicarem em janelas, como o Studio no Wine. O `ydotoold` não fica ligado: sobe só quando necessário (`sudo ydotoold --socket-path=/tmp/.ydotool_socket --socket-own=$(id -u):$(id -g)`) |
| **adb** | apt | Para agentes controlarem o celular Android (via `mobile-mcp`). Ative a Depuração USB no celular e autorize o PC; o servidor adb não fica ligado (`adb kill-server` para parar) |
| **Blender LTS** | snap oficial (`blender`, canal `*lts/stable` mais recente, `--classic`) | Animação 3D renderizada por script (`blender -b -P cena.py`), com EEVEE na GPU AMD. Ex.: vídeos do Tomei |
| **ffmpeg** | apt | Para agentes montarem vídeos de tela (ex.: trailer de produto a partir de quadros capturados do Studio com `xwd`, já que o `x11grab` sai preto em janelas desenhadas pela GPU) |
| **LibreOffice Calc (sem interface) e openpyxl** | apt (`libreoffice-calc-nogui`, `python3-openpyxl`) | Para agentes gerarem planilhas `.xlsx` e recalcularem as fórmulas sem abrir janela (`soffice --headless`), em testes de produtos digitais |
| **Swap em zram** | `systemd-zram-generator`: metade da RAM (máx. 8 GB), zstd, prioridade 100; `vm.swappiness=180` e `vm.page-cluster=0` em `/etc/sysctl.d/99-zram.conf` | Swap comprimido na RAM, usado antes do `/swap.img` (que fica como reserva). Evita que picos de memória virem pressão alta e o `systemd-oomd` mate o app |
| **Dual boot com Windows** (só se o `os-prober` achar um Windows, em UEFI) | Ubuntu em 1º na ordem de boot (`efibootmgr -o`); entrada própria "Windows" em `/etc/grub.d/09_windows` (1ª do menu); `/etc/default/grub.d/90-dual-boot.cfg`: menu sempre visível, **10 s**, **Windows pré-selecionado**, sem memtest e sem a entrada duplicada do os-prober; `timedatectl set-local-rtc 1` | O Windows se põe em 1º na UEFI e o PC pulava o GRUB. **Placas MSI** (e outras com prioridade própria) desfazem o `efibootmgr` a cada boot: na BIOS (Del no boot, ou a entrada "UEFI Firmware Settings" do menu), em *Settings → Boot*, ponha o `ubuntu` em **Boot Option #1** (e em *UEFI Hard Disk Drive BBS Priorities*, se existir) e salve com F10. Relógio em hora local evita o Windows abrir 3 h adiantado depois do Ubuntu (o Brasil não tem horário de verão); vale a partir do próximo boot do Ubuntu. Desfazer: apague o `.cfg` e o `09_windows`, `sudo update-grub` e `sudo timedatectl set-local-rtc 0` |
| **Gradle: React Native só x86_64** | `reactNativeArchitectures=x86_64` em `~/.gradle/gradle.properties` | Builds Android locais compilam o C++ só para o emulador, em vez de 4 arquiteturas que esgotam a RAM. Celular conectado via `expo run:android` e EAS não são afetados; APK local para celular: `-PreactNativeArchitectures=arm64-v8a` |

Os repositórios usam o formato moderno do apt (`.sources`, deb822) com chave GPG em `signed-by`, sem `apt-key`.

## Como rodar

```bash
chmod +x ubuntu-first-steps.sh
./ubuntu-first-steps.sh
```

Para reaplicar só as configurações do usuário (zsh, fonte, Node, GitHub), sem senha e sem `apt`:

```bash
./ubuntu-first-steps.sh --skip-system
```

Para também liberar **sudo e pkexec sem senha** (só em PC pessoal: qualquer programa do seu usuário vira root sem confirmação):

```bash
./ubuntu-first-steps.sh --sudo-sem-senha
# para desfazer:
sudo rm /etc/sudoers.d/90-nopasswd-$USER /etc/polkit-1/rules.d/49-nopasswd-$USER.rules
```

- **sudo**: o arquivo em `/etc/sudoers.d` é validado com `visudo -c` antes de ser instalado, então um erro nele não quebra o sudo.
- **pkexec** e janelas de administrador do GNOME: regra do polkit válida **só na sessão local ativa**. Via ssh, a senha continua sendo pedida.

Outro teclado (o padrão é o brasileiro ABNT2):

```bash
KB_LAYOUT=us KB_MODEL=pc105 ./ubuntu-first-steps.sh
```

Para outra pessoa ou outro email:

```bash
GIT_NAME="Fulano" GIT_EMAIL="fulano@email.com" ./ubuntu-first-steps.sh
```

Ao rodar:
1. A senha é pedida **uma vez**: no terminal, ou numa janela gráfica se não houver terminal.
2. No fim, o `gh` mostra um código. Abra https://github.com/login/device, cole o código e autorize.
3. Faça **logout/login** ou reinicie. Só então valem o Zsh como padrão e o grupo `docker`.

O script termina com uma **verificação** de shell padrão, grupo docker, SSH com GitHub, `gh` e versões instaladas.

## Variáveis de ambiente (`~/.env`)

Coloque as suas variáveis em `~/.env`, uma por linha:

```bash
OPENAI_API_KEY=sk-...
DATABASE_URL="postgres://user:pass@localhost:5432/db"
```

Elas são exportadas automaticamente em **todo** zsh: terminal, scripts e comandos não interativos (inclusive os que o Claude Code executa). O arquivo tem permissão `600`, então só o seu usuário consegue ler.

- Apps abertos pelo Dock/menu **não** leem esse arquivo. Para variáveis que eles precisem ver, use `~/.config/environment.d/*.conf` (vale a partir do próximo login).
- Não guarde a senha do sistema aqui. Com `--sudo-sem-senha` ela não é necessária, e uma variável de ambiente fica visível para todos os processos filhos.

## Claude Code e omp: instruções compartilhadas

Os dois agentes leem **o mesmo arquivo** de instruções globais:

```
~/.claude/CLAUDE.md            ← lido pelo Claude Code
~/.omp/agent/AGENTS.md  ──→    link simbólico para o arquivo acima (lido pelo omp)
```

Ele diz quem é o usuário, em que idioma responder, que o sudo não pede senha, onde ficam as variáveis (`~/.env`) e que toda mudança no sistema deve entrar nestes scripts. O modelo está em [`claude/CLAUDE.md`](claude/CLAUDE.md). Numa máquina nova ele é copiado só se ainda não existir um, para não sobrescrever edições locais.

O omp também é configurado com:
- `skills.enableClaudeUser` e `commands.enableClaudeUser`: usa as skills e comandos de `~/.claude/`
- `tools.approvalMode = yolo`: não pede aprovação a cada comando
- Modelo padrão `anthropic/claude-opus-5-5`

Para continuar no omp uma conversa começada no Claude Code: `omp --from-claude`.

## Claude: uma conta por empresa

Cada empresa tem uma pasta em `~/projects` (`PROJETOS`). Os projetos pessoais ficam na raiz. A conta do Claude é escolhida pela pasta, sem logout:

| Onde | Conta | CLI (`claude`) | Desktop |
|---|---|---|---|
| `~/projects/*` (pessoal) e `~/projects/tomei` | principal | `~/.claude` | app **Claude** normal |
| `~/projects/twygo` | da twygo | `~/.claude-twygo` (via `.envrc` + direnv) | **Claude (twygo)** no menu: instância separada |

- Empresas com conta própria ficam em `CLAUDE_PERFIS` (padrão `twygo`); as demais pastas em `EMPRESAS`. Para mais uma: `CLAUDE_PERFIS="twygo acme" ./ubuntu-first-steps.sh --skip-system`.
- Cada instância tem o próprio login e as próprias sessões da aba Code. O Desktop de um perfil grava o histórico do Claude Code na mesma pasta que o CLI usa naquela empresa, então o `/resume` vê as sessões dos dois lados.
- Contexto da empresa (stack, convenções, comandos de teste): ponha um `CLAUDE.md` na pasta dela; vale para todos os repositórios dentro.

**Primeiro login de cada conta** (uma vez):

```bash
cd ~/projects/twygo && claude           # CLI: faz login na conta da twygo
claude-desktop-perfil twygo --login     # Desktop: login na janela "twygo", depois Enter no terminal
```

O navegador devolve o login por um link `claude://`, que o sistema entrega ao app padrão. O `--login` aponta esses links para o perfil até você teclar Enter. Sem ele, o login cairia na instância principal.

**Como funciona:** o Claude Desktop assinado ignora `--user-data-dir` e `CLAUDE_USER_DATA_DIR`, mas a pasta de dados sai do `XDG_CONFIG_HOME`. O `claude-desktop-perfil` abre o app com `XDG_CONFIG_HOME=~/.config/claude-perfis/<empresa>`, `CLAUDE_CONFIG_DIR=~/.claude-<empresa>` e `GH_CONFIG_DIR=~/.config/gh`. Os shells que o app abre voltam ao `~/.config` normal (linha no `~/.zshenv`), para `gh`, `git` e VS Code não mudarem. É um contorno não documentado pela Anthropic: se uma atualização quebrar, o CLI continua funcionando por pasta.

Limites: o GNOME agrupa as janelas de todas as contas no mesmo ícone do Claude; os atalhos "Novo chat" e "Nova sessão" do ícone abrem na conta principal.

## Claude: rtk, caveman, ponytail e skills do Matt Pocock

Instalados em **todos os perfis** (`~/.claude` e `~/.claude-<perfil>` de cada `CLAUDE_PERFIS`), então valem no CLI e em qualquer sessão da aba Code do Claude Desktop, em todas as contas:

| O quê | Como | Para quê |
|---|---|---|
| [rtk](https://github.com/rtk-ai/rtk) | `.deb` do release oficial (checksum conferido) + `rtk init -g` | Hook `PreToolUse` que comprime a saída de `git`, testes, `ls` etc. antes de chegar ao modelo. `rtk gain` mostra a economia |
| [caveman](https://github.com/JuliusBrussee/caveman) | plugin `caveman@caveman` | Respostas curtas, código e comandos intactos. `stop caveman` desliga na sessão; `/caveman ultra` aperta |
| [ponytail](https://github.com/DietrichGebert/ponytail) | plugin `ponytail@ponytail` | Escreve o mínimo de código que resolve. `/ponytail lite\|full\|ultra\|off`, `/ponytail-review`, `/ponytail-audit` |
| [skills do Matt Pocock](https://github.com/mattpocock/skills) | plugin `mattpocock-skills@claude-plugins-official` | `/grill-me`, `/grill-with-docs`, `/tdd`, `/diagnosing-bugs`... Rode `/setup-matt-pocock-skills` uma vez por repositório |

Os plugins ficam em escopo de usuário e se atualizam sozinhos. Só o caveman "voz" e as skills: o proxy do caveman (`npx @caveman-ai/cli`) e o `rtk-proxy` não são instalados, porque rodam um daemon. Os hooks precisam do `node` no PATH (NVM). Novo perfil: rode o script com `CLAUDE_PERFIS` atualizado.

## Docker sob demanda

Para não pesar no boot, o daemon do Docker não sobe com o sistema: ele inicia no primeiro comando `docker`, com ~1 s de atraso só nessa primeira vez. Containers com `restart: always` só voltam depois que você rodar algum comando `docker`.

Se preferir o Docker sempre ligado:

```bash
sudo systemctl enable --now docker.service containerd.service
```

## Androids headless (Redroid)

Androids 14 leves em container (um por conta), sem Android Studio: ~600 MB de RAM cada, GPU do host (mesa) e tradução ARM inclusa. O script instala o `scrcpy` e deixa o módulo `binder_linux` carregando no boot.

```bash
cp -r redroid ~/redroid          # edite ~/redroid/contas.txt: linha N = nome do contaN
~/redroid/tela.sh                # sobe todos e abre as telas (ou: ./tela.sh 2)
~/redroid/instalar-loja.sh       # Aurora Store (F-Droid) em todos; apps vêm do Google Play
~/redroid/novo.sh "Nome"         # cria mais um, já com nome, fuso de SP e Aurora
```

Cada Android guarda seus dados em `~/redroid/data/contaN` e responde no adb em `127.0.0.1:555N`. Para instalar um APK: `./instalar.sh app.apk` (só em um: `SO=N`). Para parar: `docker compose -f ~/redroid/compose.yml stop`.

## Problemas conhecidos (já tratados pelo script)

- **Símbolos do agnoster quebrados ou desalinhados**: o `fonts-powerline` sozinho só "empresta" os símbolos de outra fonte. O script instala a MesloLGS NF, que já tem os glifos. Feche e abra o terminal depois de rodar.
- **`claude: command not found` no zsh**: o instalador do Claude Code só adiciona `~/.local/bin` ao `.bashrc`. O script coloca esse diretório no PATH do zsh e da sessão gráfica.
- **`gh` diz "token is invalid" depois do primeiro logout**: numa instalação nova, o chaveiro "Login" do GNOME só é criado no primeiro login, e o token salvo antes disso fica em outro chaveiro. Ao rodar de novo, o script encontra esse token e o regrava, sem pedir novo login.
- **App (ex.: OpenBot) fechado com "killed due to memory pressure"**: o `systemd-oomd` mata o grupo inteiro quando a pressão de memória passa de 50% por 20 s, mesmo com RAM sobrando no resto do tempo. Causa típica: build Android de React Native compilando C++ para 4 arquiteturas em paralelo. O script liga swap em zram e limita os builds locais a x86_64. Confira com `journalctl -u systemd-oomd` e `swapon --show`.

## Mudanças em relação à versão antiga

- Node 18 fixo → LTS sempre atual; `npm i -g yarn` → Corepack
- Chave RSA + copiar e colar no GitHub → ed25519 cadastrada pelo `gh`
- `apt-key` / `.list` → keyrings + `.sources` (deb822)
- `chsh` interativo → `usermod -s`; instalador do Oh My Zsh não abre mais um shell no meio do script
- Corrigido o download do `get-docker.sh` que não era usado
- Adicionados: `gh`, atualização completa do sistema, plugins de autosugestão e realce de sintaxe, verificação final
