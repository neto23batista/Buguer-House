# Burger House

Aplicação PHP/MySQL para hamburgueria: cardápio responsivo, carrinho, checkout, painel da equipe, cozinha e acompanhamento do pedido. O fluxo é **retirada no balcão com pagamento presencial**. Não há entrega ou pagamento online.

![Cardápio em desktop](docs/screenshots/storefront-desktop.png)

<details><summary>Visualização no celular</summary>

![Cardápio no celular](docs/screenshots/storefront-mobile.png)

</details>

<details><summary>Acompanhamento do pedido</summary>

![Acompanhamento do pedido](docs/screenshots/order-tracking.png)

</details>

## Executar com Docker

Use Docker Engine com Compose. A imagem contém FrankenPHP, PHP 8.4, `pdo_mysql` e GD. O servidor usa a conta `www-data` e escuta na porta interna 8080 por padrão. O Compose fornece MySQL 8.4 com volume persistente.

```powershell
Copy-Item .env.example .env
docker compose up --build -d
```

No Bash, use `cp .env.example .env`. Abra [a loja](http://localhost:8080) e [o painel](http://localhost:8080/admin/). O serviço `migrate` aplica o banco antes de iniciar `web`; consulte erros com `docker compose logs migrate web`. O Compose destina-se ao desenvolvimento local, com HTTP e senhas de exemplo. O volume `mysql-data` preserva os dados quando os containers são recriados.

A primeira instalação começa **pausada e sem endereço**. Configure acesso administrativo, endereço, horários, produtos e preços antes de receber pedidos. A aplicação trabalha com pedidos reais; testes devem usar uma instalação e um banco separados.

Para criar a senha administrativa no PowerShell:

```powershell
$secret = Read-Host 'Senha do painel' -AsSecureString
[System.Net.NetworkCredential]::new('', $secret).Password | php -r 'echo password_hash(rtrim(fgets(STDIN)), PASSWORD_DEFAULT), PHP_EOL;'
```

Se não houver PHP instalado, substitua `php` por `docker compose run --rm -T --no-deps web php`. Copie o hash completo para `ADMIN_PASSWORD_HASH` no `.env`, entre **aspas simples** para preservar os caracteres `$`, e defina `ADMIN_USER`. Recrie a aplicação com `docker compose up -d --force-recreate web`. O PHP lê variáveis do processo; o Compose injeta os valores de `.env`.

## Executar sem Docker

Requisitos: PHP 8.1 ou superior com `pdo_mysql` e GD, MySQL 8.0.22 ou superior (ou TiDB, conforme seção abaixo) e um banco previamente provisionado. Para desenvolvimento local, crie o banco com um usuário administrativo:

```sql
CREATE DATABASE burger_house CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

No PowerShell, configure credenciais próprias:

```powershell
$env:APP_ENV = 'development'
$env:DB_HOST = '127.0.0.1'
$env:DB_PORT = '3306'
$env:DB_NAME = 'burger_house'
$env:DB_USER = 'seu-usuario'
$env:DB_PASSWORD = 'sua-senha'
$env:SESSION_DRIVER = 'mysql'
php bin/migrate.php
php -S 127.0.0.1:8000 -t public
```

No Bash, use `export NOME='valor'` para as mesmas variáveis. Configure também `ADMIN_USER` e `ADMIN_PASSWORD_HASH` no ambiente do servidor. `php -S` deve ser usado apenas no desenvolvimento.

## Migrações e atualizações

```sh
php bin/migrate.php
```

O comando seleciona o banco de `DB_NAME`, que já deve existir. Não cria banco nem usuário e não troca para um nome fixo. Atende instalação nova e instalações antigas dos seis SQLs originais: mantém catálogo, configurações e pedidos, converte tokens antigos e acrescenta sessões e índices dos relatórios.

`schema_migrations` registra versão, checksum e data; um advisory lock do MySQL impede dois migradores simultâneos. Executar novamente não reaplica versões registradas. O comando recusa arquivos históricos cujo checksum mudou; crie nova migração e acrescente-a ao manifesto de `bin/migrate.php`. O checksum normaliza quebras de linha Windows/Linux. Como DDL do MySQL confirma implicitamente, cada arquivo deve permitir nova execução após falha parcial. Faça backup antes de atualizar uma instalação com dados.

`php bin/migrate.php --check` confere em leitura os registros e checksums exigidos por esta revisão. Uma migração pendente, um histórico divergente ou uma falha de conexão encerra o comando com código diferente de zero.

Os SQLs usam o banco da conexão. `report-indexes.sql` verifica `INFORMATION_SCHEMA` antes de criar índices, inclusive em tabelas antigas. O servidor web não aplica migrações: execute-as antes de direcionar tráfego à nova versão.

## TiDB Cloud Starter

TiDB Cloud Starter no modo compatível com MySQL pode ser usado como banco externo. A suíte de integração passou localmente com **TiDB v8.5.5 e MySQL 8.4**, incluindo migrações, confirmação concorrente de pedidos e sessões compartilhadas.

Configure `DB_HOST`, `DB_PORT`, `DB_USER` e `DB_PASSWORD` com os dados do diálogo **Connect** do provedor. `DB_NAME` deve apontar para um banco que já exista; o migrador cria as tabelas nesse banco. Ative `DB_SSL_REQUIRED=1` e use as CAs do sistema disponíveis na imagem ou configure `DB_SSL_CA`/`DB_SSL_CA_BASE64` com a CA indicada pelo provedor. O endpoint público exige [conexão TLS verificada](https://docs.pingcap.com/tidbcloud/secure-connections-to-serverless-clusters/).

O migrador detecta TiDB e adapta automaticamente `DEFAULT (UTC_TIMESTAMP())` para `DEFAULT CURRENT_TIMESTAMP`; a conexão permanece em UTC. Os arquivos históricos e seus checksums ficam intactos. O checkout usa `FOR UPDATE` nos produtos e nas configurações da loja, compatível com ambos os bancos; os pedidos são brevemente serializados pelo registro de configurações.

Para manter a instância gratuita, deixe **Monthly Spending Limit em US$ 0**, conforme a [documentação oficial de criação do Starter](https://docs.pingcap.com/tidbcloud/create-tidb-cluster-serverless/?plan=starter). Ao atingir a cota gratuita, novas conexões podem ser recusadas e conexões existentes sofrem restrições; confira as [cotas e o limite de gastos](https://docs.pingcap.com/tidbcloud/manage-serverless-spend-limit/).

## Vercel com container

Utilize o **Container Runtime (Beta)** e o Dockerfile incluído, conforme o [guia oficial de PHP com Docker na Vercel](https://vercel.com/kb/guide/deploy-php-on-vercel-with-docker). Conecte o repositório, selecione o runtime de containers e mantenha a raiz do projeto no diretório do Dockerfile. O container atende a porta de `PORT`, e o Caddy publica somente `public/`.

Provisione MySQL externo compatível, preferencialmente na mesma região da aplicação. O MySQL do Compose é local; o banco de produção não fica no disco do container. Sessões ficam em `web_sessions` no MySQL para sobreviver a reinícios e funcionar entre instâncias.

Configure no painel da hospedagem:

- `APP_ENV=production` e `APP_URL=https://seu-dominio` com a origem pública definitiva.
- `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` e `DB_PASSWORD` do MySQL externo.
- `DB_SSL_REQUIRED=1`; use **uma** opção de CA: `DB_SSL_CA` com caminho legível ou `DB_SSL_CA_BASE64` com o PEM codificado. A imagem também possui CAs do sistema para certificados públicos.
- `SESSION_DRIVER=mysql`, `SESSION_TTL_SECONDS=43200` e `SESSION_COOKIE_SECURE=1`.
- `ADMIN_USER` e `ADMIN_PASSWORD_HASH`; opcionalmente `OPERATOR_USER` e `OPERATOR_PASSWORD_HASH` com outro login.
- `STORE_CONTACT_PHONE` para publicar o telefone verdadeiro com DDD. Endereço e horários são configurados no painel; `STORE_PICKUP_ADDRESS` é alternativa quando o cadastro está vazio.
- `TRUSTED_PROXIES` com os endereços/CIDRs reais do ingress autorizado pela hospedagem. O rate limit usa `REMOTE_ADDR`; confirme o IP do cliente antes da abertura. Não confie em toda a internet como proxy.

Produção exige sessões MySQL, cookies `Secure` e TLS verificado para banco remoto. `DB_CONNECT_TIMEOUT` tem padrão de 5 segundos e `DB_READ_TIMEOUT`, de 10 segundos. Use `.env.production.example` como referência das variáveis e preencha os valores vazios com os dados da loja. Cadastre segredos na hospedagem; não os inclua na imagem nem no Git. `.env.example` e o Compose são destinados ao desenvolvimento local.

Antes do primeiro deploy, execute migrações com as mesmas variáveis do banco. Exemplo com arquivo privado ignorado pelo Git:

```sh
docker build -t burger-house .
docker run --rm --env-file .env.production burger-house php bin/migrate.php
```

O formato de `docker run --env-file` usa valores literais: nesse arquivo, escreva hashes sem aspas. As aspas simples indicadas para `.env` pertencem ao formato do Docker Compose.

Com a revisão aprovada em Git, o projeto vinculado pela CLI da Vercel e as permissões do banco atualizadas, publique pelo PowerShell:

```powershell
.\bin\publish.ps1 -MigrationEnv 'C:\segredos\burger-house\migration.env'
```

O arquivo privado deve apontar para o mesmo banco usado pela loja. O comando exporta o commit atual, atualiza a base de vulnerabilidades do Trivy e verifica os pacotes da imagem. Um alerta alto ou crítico com correção disponível, ou uma falha na verificação, interrompe a publicação. O comando também executa `--check` com a credencial de implantação. A Vercel reconstrói e verifica a imagem antes de preparar a versão. O domínio recebe a versão após a resposta saudável de `/health.php` com a conta web.

O relatório completo acompanha a imagem em `/usr/local/share/burger-house/runtime-security.sarif`. No GitHub Actions, o artefato `runtime-security` fica disponível inclusive quando a política bloqueia a imagem. O Compose local usa o estágio de desenvolvimento `runtime`. Para verificar a imagem de produção localmente, execute `docker build --no-cache-filter security-scan,security-gate -t burger-house:verificada .`.

## Preparar a primeira loja

1. Provisione o banco de produção separado da instalação de desenvolvimento/homologação. Aplique as migrações e configure backup com restauração verificada. Não copie os pedidos usados nos testes para a operação real.
2. Configure o domínio com HTTPS e as variáveis de `.env.production.example` na hospedagem. Use credenciais próprias para o dono, o banco e a manutenção; mantenha a loja pausada durante a preparação.
3. No painel, confira endereço de retirada, prazo, horários e exceções. Configure o telefone de contato por `STORE_CONTACT_PHONE` na hospedagem. Revise nomes, descrições, fotos, disponibilidade e preços de todos os produtos: o catálogo inicial é apenas um ponto de partida.
4. Crie os acessos individuais em Equipe e valide, em homologação, um pedido completo: carrinho, confirmação, acompanhamento privado, senha de retirada, cozinha, pagamento presencial e fechamento/reabertura do caixa.
5. Execute os testes com banco dedicado conforme a seção Testes. Na produção, confira `/health.php`, login, cardápio e configurações; só então despause a loja no painel para receber pedidos reais.

O checkout registra pedidos para retirada no balcão; o pagamento é registrado pela equipe no momento da retirada. Não há cobrança online. Sem o cadastro e a validação da loja, a preparação do código não representa liberação para atendimento.

## Permissões do banco

A migração 014 acrescenta o histórico de correções de recebimentos. Aplique as migrações com `php bin/migrate.php` antes de ativar a nova versão e confira os privilégios abaixo.

A conta de migração precisa criar/alterar tabelas e índices e ler/gravar os dados iniciais. Em produção, a conta web precisa somente:

- `products`: `SELECT`, `INSERT` e `UPDATE` nos campos editáveis do catálogo e em `revision`.
- `orders`: `SELECT`, `INSERT` e `UPDATE(status, updated_at)`.
- `order_items`, `order_tracking` e `order_status_events`: `SELECT`, `INSERT`.
- `store_settings`: `SELECT` e `UPDATE(pickup_address, prep_minutes, paused, schedule, exceptions, revision)`.
- `product_photos`: `SELECT`, `INSERT`, `UPDATE(digest)`. Fotos enviadas fazem parte do backup do banco.
- `staff_accounts`: `SELECT`, `INSERT`, `UPDATE(password_hash, active, revision)`.
- `pickup_sequences`: `SELECT`, `INSERT`, `UPDATE(last_number)`. Em `pickup_tickets`, `payments`, `payment_method_changes` e `cash_events`: `SELECT`, `INSERT`.
- `cash_days`: `SELECT`, `INSERT`, `UPDATE(business_date, counted_cents, closed_by, closed_at, revision)`.
- `web_sessions`, `admin_login_attempts` e `order_rate_limits`: `SELECT`, `INSERT`, `UPDATE`, `DELETE`.

A conta web não precisa de acesso a `schema_migrations`, `mysql.user`, `CREATE`, `ALTER` ou `DROP`. Use permissões por tabela se o provedor não suportar a restrição por coluna na versão instalada. Não atribua uma role global de leitura/escrita: os privilégios das roles se somam. Confira `SHOW GRANTS` da conta efetivamente usada pelo container e mantenha a credencial do migrador fora da Vercel. Configure usuário e origem permitida no provedor. O Compose usa uma conta com permissões no banco de desenvolvimento.

## Operação

O dono acessa Pedidos, Cozinha, Cardápio, Loja, Relatórios, Equipe e Caixa. Em Equipe, cria logins individuais de operador, troca senhas e desativa acessos. A troca de senha e a desativação invalidam as sessões do colaborador. Os logins existentes no ambiente continuam disponíveis.

Cada novo pedido recebe uma senha numérica por dia de criação (horário de Brasília). No balcão, a busca aceita essa senha com a data ou o código completo, inclusive de pedidos antigos. O acompanhamento externo requer o link privado.

O cardápio e a confirmação descontam o tempo de preparo do fim do atendimento contínuo. Com fechamento às 22h e preparo de 25 minutos, o último pedido entra às 21h35 em ponto. Turnos encostados e horários de madrugada contam como um único período. Datas especiais substituem o horário daquela data.

Na retirada, confira o total do cartão da cozinha e registre a forma recebida. No extrato do caixa, o dono pode expandir o pagamento e corrigir a forma mediante justificativa. Para um dia fechado, reabra o caixa, faça a correção e confira os valores antes de fechar novamente. O extrato guarda responsável, horário e formas anterior e nova de cada correção.

Ao concluir uma retirada, o atendente registra dinheiro, Pix ou cartão. O caixa contabiliza os recebimentos pelo dia local de pagamento. Para fechar, informe apenas o dinheiro das vendas, descontando o fundo de troco. O responsável pode consultar dias anteriores e reabrir um caixa para novos recebimentos. O histórico registra o responsável e a diferença entre contado e esperado. O caixa contabiliza os pagamentos registrados a partir da implantação.

O fluxo é Recebido → Em preparo → Pronto para retirada → Concluído; cancelamentos exigem motivo e geram histórico. Cozinha e confirmação atualizam a cada oito segundos com a página visível. Links privados duram três dias e exibem andamento e itens, sem nome ou telefone do cliente.

O checkout aceita até 40 unidades, três pedidos por telefone e 20 por origem em 15 minutos. Prazo de preparo, preço, composição, nome e apresentação dos produtos são conferidos ao confirmar; mudanças relevantes no produto, carrinho ou endereço exigem revisão. A sessão administrativa expira após oito horas sem atividade ou 12 horas desde o login; a retenção do armazenamento é de pelo menos 12 horas. Perder a sessão do carrinho mantém um aviso com recarga antes de novos envios.

O login bloqueia a origem após cinco falhas em cinco minutos. Falhas distribuídas para a mesma conta acrescentam atraso progressivo e limitado, depois de liberar os locks; não bloqueiam uma senha correta de outra origem. Isso preserva a disponibilidade do dono sem dispensar a proteção por origem. Na Vercel, o IP vem do `X-Forwarded-For` sobrescrito pela plataforma, somente quando o ambiente de execução tem `VERCEL=1`; fora dela, vem do servidor configurado com proxies confiáveis.

Relatórios usam a **data de criação** do pedido para quantidades, valor concluído, ticket médio, mais vendidos e cancelamentos. O indicador de pontualidade compara o primeiro registro de pronto com o horário prometido, apenas para pedidos com ambos os registros. Não conciliam receita por data de pagamento. O dono pode escolher uma imagem existente ou enviar JPEG, PNG e WebP pelo painel. O servidor valida, redimensiona e grava a foto no banco como JPEG. A execução sem Docker requer a extensão GD para uploads.

As consultas do relatório compartilham um snapshot em leitura consistente. A fila e os pedidos recentes são ordenados por data, com ID para desempate, inclusive em TiDB com múltiplos nós. URLs de CSS e JavaScript carregam uma versão derivada do conteúdo, evitando misturar assets antigos com uma página nova.

Na implantação, mantenha raiz web em `public/`, HTTPS no domínio e omita query strings de `checkout.php` nos logs de acesso: elas podem conter links privados. Proteja logs e backups. Expirar um link ou uma sessão não exclui o pedido; defina retenção e anonimização de nomes, telefones e observações conforme a operação.

## Limpeza programada

O armazenamento MySQL configura coleta de sessões com probabilidade de 1/100 e lotes de até 500 registros expirados. A manutenção diária complementa essa coleta e limpa também os limites vencidos de login e pedidos. `vercel.json` agenda o endpoint interno diariamente, entre 03h e 03h59 no horário de Brasília no plano Hobby. Defina `CRON_SECRET` como um segredo aleatório de pelo menos 32 caracteres no ambiente de produção; o endpoint exige `Authorization: Bearer ...` e não cria uma sessão de navegador. Nunca coloque o segredo na URL ou no Git.

Também é possível executar a rotina por CLI com a conta restrita da aplicação:

```sh
php bin/maintenance.php --dry-run
php bin/maintenance.php
```

Os padrões são `MAINTENANCE_BATCH_SIZE=500`, `MAINTENANCE_MAX_BATCHES=20` e `MAINTENANCE_MAX_SECONDS=10`. Uma trava impede duas execuções simultâneas e o orçamento limita o trabalho por chamada. O resultado informa contagens, sem dados dos clientes.

`ORDER_PII_RETENTION_DAYS=0` deixa a anonimização **desativada**. Depois de definir uma política adequada, um valor positivo anonimiza apenas nome, telefone e observações de pedidos concluídos/cancelados cujo início e última alteração são anteriores ao prazo; preserva itens, valores e histórico. Em instalações com grants por coluna, essa opção exige também `UPDATE(customer_name, customer_phone, notes)` na conta de manutenção; prefira uma credencial separada para executar o CLI se a conta web não deve ter esse acesso. A limpeza padrão de sessões e limites não precisa dessas colunas. Confira primeiro com `--dry-run` e mantenha backup. Nenhum pedido ativo é anonimizado.

## Backup e restauração

Use preferencialmente backups automáticos do provedor e teste a restauração em outro banco. Os scripts opcionais `bin/backup.ps1` e `bin/backup.sh` usam `mysqldump`, snapshot consistente de InnoDB, UTF-8 e arquivo privado de opções, sem senha na linha de comando. Eles não leem `.env`.

Crie fora do repositório um arquivo restrito à conta de backup:

```ini
[client]
host=seu-host
port=3306
user=seu-usuario-de-backup
password=sua-senha
ssl-mode=VERIFY_IDENTITY
ssl-ca=/caminho/para/ca.pem
```

O usuário deve poder ler os dados e metadados incluídos pelo `mysqldump`. Em Unix, aplique `chmod 600`; no Windows, restrinja a ACL. Ajuste TLS para o ambiente quando usar banco local.

PowerShell:

```powershell
$env:MYSQL_BACKUP_CONFIG = 'C:\segredos\mysql-backup.cnf'
$env:DB_NAME = 'burger_house'
.\bin\backup.ps1
```

Bash:

```sh
export MYSQL_BACKUP_CONFIG='/caminho/privado/mysql-backup.cnf'
export DB_NAME='burger_house'
bash bin/backup.sh
```

O resultado fica em `backups/` ou no diretório passado ao script. Copie os backups para armazenamento externo e aplique retenção. O Git ignora `backups/`.

Para **testar a restauração**, provisione um banco separado, como `burger_house_restore_test`, e uma conta autorizada a criar tabelas. No Bash:

```sh
mysql --defaults-extra-file="$MYSQL_BACKUP_CONFIG" --default-character-set=utf8mb4 burger_house_restore_test < backups/seu-backup.sql
```

No PowerShell, use `source` do cliente, evitando recodificação do SQL pelo shell:

```powershell
mysql "--defaults-extra-file=$env:MYSQL_BACKUP_CONFIG" --default-character-set=utf8mb4 --database=burger_house_restore_test --execute="source C:/backups/seu-backup.sql"
```

Confira contagens de pedidos/itens, totais, configurações e acesso com uma aplicação isolada apontando para esse banco. Não restaure sobre produção para realizar um teste.

## Testes

PHP e Node precisam estar disponíveis:

```sh
php tests/run.php
```

O comando executa configuração/TLS, origem do cliente, adaptação de migrações para TiDB, carrinho, horários, sessões e interações JavaScript. Com banco dedicado, inclui regressões de alteração do produto, snapshot de relatórios, ordenação, login distribuído e manutenção. Integração com o banco é opcional localmente e obrigatória no CI. No PowerShell:

```powershell
$env:DB_TEST_DSN = 'mysql:host=127.0.0.1;port=3307;dbname=burger_house_test;charset=utf8mb4'
$env:DB_TEST_USER = 'seu-usuario-de-teste'
$env:DB_TEST_PASSWORD = 'sua-senha-de-teste'
$env:REQUIRE_DB_TESTS = '1'
php tests/run.php
```

Crie previamente banco **dedicado** terminado em `_test` ou iniciado por `bh_test_`; outro nome é recusado antes de alterações. A suíte aplica migrações, cria fixtures temporárias, restaura a loja e remove seus dados. Não use o banco da loja. Também aceita `DB_*` com `REQUIRE_DB_TESTS=1`. Conexão obrigatória que falha encerra o processo com erro.

Integração cobre persistência, preço/endereço alterados, loja fechada/pausada, limites, links privados, login/perfis, sessões compartilhadas, relatórios e corridas reais de confirmação e status com dois processos PHP. O CI usa MySQL 8.4, TiDB 8.5.5, PHP 8.4 e Node 22, verifica sintaxe, aplica a política de vulnerabilidades da imagem, valida o Caddy com privilégios reduzidos e executa as regressões de navegador.

Com o mesmo banco de teste local configurado, execute os testes reais de navegador:

```sh
npm ci
npx playwright install chromium
npm run test:e2e
```

O runner só aceita banco local dedicado, inicia e encerra um servidor PHP isolado e restaura as fixtures. Chromium desktop e celular verificam modal/foco/teclado, perda de sessão, desconexão sem repetição de POST e feedback/envio único do checkout. O cenário de envio único intercepta a resposta. Os cenários de operação criam pedidos fictícios no banco dedicado, verificam cozinha, acompanhamento e relatório e removem os pedidos ao terminar. PHP de produção não depende de Node ou Playwright.

Teste manual em homologação: configure endereço e horários e despause a instalação de teste. Adicione itens ao carrinho e confira o total com os preços cadastrados. Confirme, acompanhe a cozinha e marque como pronto e concluído, informando o pagamento. Abra o link privado em outro navegador e confira o fechamento do caixa. Use dados fictícios e um banco separado da operação real.

## Decisões técnicas

- O PHP entrega páginas completas; JavaScript aprimora carrinho e atualizações automáticas. O fluxo básico também funciona sem JavaScript.
- Valores são inteiros em centavos. A confirmação usa transação, preços conferidos no servidor e uma cópia dos itens para preservar o histórico.
- Uma chave de confirmação impede pedidos duplicados. Sessões MySQL usam locks para serializar alterações do mesmo carrinho entre instâncias.
- A raiz pública contém apenas páginas e assets; credenciais e perfis da equipe vêm do ambiente. Migrações e backups são comandos separados do atendimento web.

## Estrutura e créditos

`public/` é a raiz web; `app/` reúne regras e templates; `database/`, migrações; `bin/`, comandos operacionais; `tests/`, verificações. A imagem de produção não requer Node para atender a loja.

As imagens de produtos foram geradas com ImageGen. A foto da página inicial é de [Peter Dawn no Unsplash](https://unsplash.com/photos/sxZ_Ca6MkWM), sob a [licença Unsplash](https://unsplash.com/license). Barlow Condensed, DM Sans e Young Serif são servidas localmente, com licenças OFL em `public/assets/fonts/`.
