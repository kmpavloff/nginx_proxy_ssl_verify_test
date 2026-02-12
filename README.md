# nginx proxy_ssl_verify demo

Демонстрация работы директивы `proxy_ssl_verify` в nginx. Показывает, как nginx-прокси проверяет SSL-сертификат апстрим-сервера при проксировании по HTTPS.

## Архитектура

```
                         Docker network
                    ┌─────────────────────────────────────────────────┐
                    │                                                 │
  Client ──:8080──► │  nginx-proxy ──────► backend-valid   (:443)     │
                    │  (port 80)           CN=backend-valid            │
                    │       │                                          │
                    │       ├────────────► backend-valid   (:8443)     │
                    │       │              SAN=DNS:backend-valid       │
                    │       │                                          │
                    │       ├────────────► backend-invalid (:443)      │
                    │       │              CN=wrong-hostname           │
                    │       │                                          │
                    │       └────────────► backend-invalid (:8443)     │
                    │                      SAN=DNS:wrong-hostname      │
                    └─────────────────────────────────────────────────┘
```

**3 контейнера:**

| Контейнер | Роль | Порты |
|---|---|---|
| `nginx-proxy` | Reverse proxy, проверяет сертификаты апстримов | 80 (внешний 8080) |
| `backend-valid` | Бэкенд с валидными сертификатами | 443 (CN), 8443 (SAN) |
| `backend-invalid` | Бэкенд с невалидными сертификатами | 443 (CN), 8443 (SAN) |

## Сертификаты

Все сертификаты подписаны общим CA (`Demo CA`), указанным в `proxy_ssl_trusted_certificate`.

| Сертификат | CN | SAN | Назначение |
|---|---|---|---|
| `cn-match` | `backend-valid` | - | CN совпадает с hostname контейнера |
| `cn-mismatch` | `wrong-hostname` | - | CN **не** совпадает с hostname контейнера |
| `san-match` | `irrelevant-cn` | `DNS:backend-valid` | SAN совпадает с hostname контейнера |
| `san-mismatch` | `irrelevant-cn` | `DNS:wrong-hostname` | SAN **не** совпадает с hostname контейнера |

## Тестовые сценарии

| Endpoint | Апстрим | Сертификат | Ожидаемый результат |
|---|---|---|---|
| `/cn-match/` | `backend-valid:443` | CN=backend-valid | **200 OK** |
| `/cn-mismatch/` | `backend-invalid:443` | CN=wrong-hostname | **502 Bad Gateway** |
| `/san-match/` | `backend-valid:8443` | SAN=DNS:backend-valid | **200 OK** |
| `/san-mismatch/` | `backend-invalid:8443` | SAN=DNS:wrong-hostname | **502 Bad Gateway** |
| `/no-verify/` | `backend-invalid:443` | CN=wrong-hostname, verify off | **200 OK** |

## Запуск

```bash
# 1. Сгенерировать сертификаты
./generate-certs.sh

# 2. Запустить контейнеры
docker compose up -d

# 3. Запустить тесты
./test.sh

# 4. Остановить
docker compose down
```

## Ожидаемый вывод test.sh

```
==============================================
 nginx proxy_ssl_verify demo
==============================================

--- CN (Common Name) ---

PASS | CN matches hostname (CN=backend-valid, host=backend-valid)
       Expected: HTTP 200
       Got:      HTTP 200

PASS | CN does NOT match hostname (CN=wrong-hostname, host=backend-invalid)
       Expected: HTTP 502
       Got:      HTTP 502

--- SAN (Subject Alternative Name) ---

PASS | SAN matches hostname (SAN=DNS:backend-valid, host=backend-valid)
       Expected: HTTP 200
       Got:      HTTP 200

PASS | SAN does NOT match hostname (SAN=DNS:wrong-hostname, host=backend-invalid)
       Expected: HTTP 502
       Got:      HTTP 502

--- Verification disabled (for comparison) ---

PASS | proxy_ssl_verify OFF (same invalid cert, but no check)
       Expected: HTTP 200
       Got:      HTTP 200
```

При ошибке верификации nginx пишет в error log:

```
upstream SSL certificate does not match "backend-invalid" while SSL handshaking to upstream
```

## Ключевые директивы nginx

```nginx
proxy_ssl_verify       on;              # включить проверку сертификата апстрима
proxy_ssl_verify_depth 1;               # глубина цепочки сертификатов
proxy_ssl_trusted_certificate /ca.crt;  # CA для проверки подписи
proxy_ssl_server_name  on;              # отправлять SNI при handshake
proxy_ssl_name         backend-valid;   # имя для проверки (по умолчанию = host из proxy_pass)
```

## Как работает проверка

1. nginx-proxy устанавливает TLS-соединение с апстримом
2. Получает сертификат апстрима и проверяет:
   - подписан ли он доверенным CA (`proxy_ssl_trusted_certificate`)
   - совпадает ли hostname апстрима с **SAN** (Subject Alternative Name) или **CN** (Common Name) сертификата
3. Hostname берётся из `proxy_pass` URL (или переопределяется через `proxy_ssl_name`)
4. Если проверка не проходит — nginx возвращает клиенту **502 Bad Gateway**

### CN vs SAN

- **CN** (Common Name) — устаревший способ указания hostname в сертификате
- **SAN** (Subject Alternative Name) — современный способ, поддерживает несколько имён и wildcards
- Если в сертификате есть SAN, то CN при проверке **игнорируется** (RFC 6125)
- В этом демо SAN-сертификаты имеют `CN=irrelevant-cn`, чтобы показать, что проверяется именно SAN

## Требования

- Docker и Docker Compose
- openssl (для генерации сертификатов)
- curl (для тестов)
