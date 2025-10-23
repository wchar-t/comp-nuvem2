# Pipeline de Arquivos com LocalStack

## Visão Geral
Este projeto demonstra um fluxo de ingestão e exposição de metadados de arquivos utilizando serviços AWS simulados via LocalStack. Objetos enviados para um bucket S3 geram eventos que disparam uma Lambda responsável por validar, mover o arquivo para um bucket de processamento e registrar metadados em uma tabela DynamoDB. Uma segunda Lambda expõe esses dados através de uma API Gateway.

## Dependências
- Docker com LocalStack em execução e acessível em `http://192.168.10.25:4566` (ajuste o endpoint conforme necessário).
- `awscli` configurado (v1 ou v2) com credenciais dummy.
- `jq`, `zip`, `curl`, `python3` e `bash`.
- Permissão de execução nos scripts (`chmod +x *.sh` caso necessário).

## Preparação do Ambiente
1. Inicie o LocalStack com suporte a S3, Lambda, DynamoDB e API Gateway.
2. Carregue as variáveis de ambiente:
   ```bash
   source .env.sh
   ```
3. Exporte `ENDPOINT` no `.env.sh` para combinar com seu host LocalStack.

## Provisionamento dos Recursos
Execute os scripts na ordem abaixo (todos assumem que você já executou `source .env.sh` no shell atual):
1. `./bootstrap.sh`  
   - Cria os buckets `ingestor-raw` e `ingestor-processed`.  
   - Cria a tabela DynamoDB `files`.  
   - Provisiona a role IAM `lambda-exec` com permissões necessárias.
2. `./prepare_lambda.sh`  
   - Empacota e cria as Lambdas `FileIngest` e `FilesAPI`.  
   - Configura variáveis de ambiente das Lambdas.  
   - Registra a notificação do bucket `ingestor-raw` para invocar `FileIngest`.
3. `./apigw.sh`  
   - Cria uma REST API Gateway `files-api`.  
   - Integra as rotas `GET /files` e `GET /files/{id}` com a Lambda `FilesAPI`.  
   - Exibe o `API_ID` e a URL de invocação do stage (`STAGE` padrão `local`).

> Anote o `API_ID` retornado por `apigw.sh`, ele será necessário para os testes.

## Testes e Fluxo de Fim a Fim
O script `test.sh` realiza o fluxo completo:
```bash
./test.sh <API_ID>
```
- Envia um arquivo exemplo para `s3://ingestor-raw/hello.txt`.  
- Aguarda o processamento e lista os objetos em `ingestor-processed`.  
- Faz um `scan` na tabela DynamoDB `files`.  
- Consome a API `GET /files` e `GET /files/{id}` via API Gateway.

Confirme que:
- O arquivo aparece no bucket `ingestor-processed`.  
- A tabela `files` contém dois registros: status `RAW` e `PROCESSED` para a mesma chave.  
- A API retorna os metadados gravados no DynamoDB.

## Arquitetura
1. **Upload S3 (`ingestor-raw`)**: um objeto é enviado e gera um evento S3.  
2. **Lambda `FileIngest`**:  
   - Faz `head` do objeto, calcula hash SHA-256 e grava item `RAW` em DynamoDB (`files`).  
   - Copia o arquivo para `ingestor-processed`, remove do bucket original e grava item `PROCESSED` com `processedAt`.  
3. **DynamoDB (`files`)**: tabela chaveada por `pk` (`file#<nome>`), armazena metadados e estado de processamento.  
4. **Lambda `FilesAPI`**: expõe `GET /files` (scan com filtros por `status`, `from`, `to`, paginação via `nextToken`) e `GET /files/{id}` (consulta individual).  
5. **API Gateway**: integra as rotas com a `FilesAPI`, permitindo consumo HTTP externo.

As variáveis de ambiente em `.env.sh` controlam credenciais dummy, região (`sa-east-1`), `ENDPOINT` LocalStack e `STAGE` do API Gateway.

## Estrutura de Arquivos
- `bootstrap.sh`: provisiona buckets, tabela DynamoDB e role IAM.  
- `prepare_lambda.sh`: empacota/deploy das Lambdas e configurações de notificação S3.  
- `apigw.sh`: constrói a API Gateway REST e integra com a Lambda `FilesAPI`.  
- `lambda_ingest.py`: implementação da Lambda de ingestão/transformação.  
- `lambda_api.py`: implementação da Lambda que consulta DynamoDB e responde ao API Gateway.  
- `test.sh`: script de verificação ponta a ponta.  
- `.env.sh` / `.env.localstack.sh`: variáveis de ambiente para comandos `aws`.

## Dicas
- Utilize o alias `awsls` definido em `.env.sh` para garantir que os comandos apontem para o endpoint LocalStack. 
- Depois de alterar as variáveis de ambiente em `*.env*`, rode facilmente o LocalStack com `sudo docker run --rm -it -p 4566:4566 -p 4510-4559:4510-4559 -v /var/run/docker.sock:/var/run/docker.sock --env-file .env localstack/localstack`

### Visualização

## Upload

<img src="./img/1.png">

## Dynamo

### O arquivo é rapidamente processado e tem seu bucket alterado

<img src="./img/2.png">

## Resposta API

<img src="./img/3.png">
