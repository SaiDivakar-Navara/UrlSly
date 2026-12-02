# Serverless URL Shortener

A serverless URL shortener built on AWS and provisioned entirely with Terraform. Paste a long URL into the web page, get back a short link, and anyone who opens that link is redirected to the original URL.

**Stack:** Terraform · AWS Lambda (Python) · API Gateway (HTTP API) · DynamoDB · HTML/CSS/JavaScript

---

## Architecture

```
 Frontend (local)        POST /shorten        ┌─────────────┐      ┌────────────────┐      ┌──────────┐
 ┌──────────────┐ ─────────────────────────▶ │             │ ───▶ │ Lambda         │ ───▶ │          │
 │ index.html   │ ◀───────────────────────── │ API Gateway │ ◀─── │ create_url     │      │ DynamoDB │
 │ app.js       │      { short_url }         │ (HTTP API)  │      └────────────────┘      │  table   │
 └──────────────┘                            │             │      ┌────────────────┐      │          │
                                             │             │ ───▶ │ Lambda         │ ───▶ │          │
 Any browser ── GET /{code} ───────────────▶ │             │ ◀─── │ redirect       │ ◀─── │          │
        ◀────────── 302 Location: long URL ─ └─────────────┘      └────────────────┘      └──────────┘
```

### How it works

**Creating a short link**
1. The user enters a long URL in the frontend and clicks **Shorten**.
2. `app.js` sends `POST /shorten` with `{"url": "..."}` to API Gateway.
3. API Gateway triggers the `create_url` Lambda.
4. The Lambda validates the URL, generates a random 7-character code, and stores `short_code`, `long_url`, `clicks` and `created_at` in DynamoDB. A conditional write guarantees an existing code is never overwritten.
5. It returns `{"short_code": "...", "short_url": "https://<api-domain>/<code>"}`.

**Following a short link**
1. Someone opens `https://<api-domain>/<code>` in a browser. The frontend is not involved.
2. API Gateway triggers the `redirect` Lambda.
3. The Lambda looks up the code, increments the click counter, and returns an HTTP `302` with a `Location` header.
4. The browser follows the redirect to the original URL. Unknown codes return `404`.

The short URL uses the API Gateway domain because the redirect logic lives behind it. The domain is read from the incoming request, so it is always correct without hardcoding.

---

## Project structure

```
url-shortener/
├── README.md
├── .gitignore
├── backend/
│   ├── create_url/app.py      # POST /shorten
│   └── redirect/app.py        # GET /{code}
├── frontend/
│   ├── index.html
│   ├── style.css
│   ├── app.js
│   └── config.js              # you create this by hand with your API URL (gitignored)
└── terraform/
    ├── versions.tf            # Terraform + provider versions, AWS provider
    ├── variables.tf           # inputs (region, project name, CORS origins)
    ├── dynamodb.tf            # table
    ├── iam.tf                 # one least-privilege role per Lambda
    ├── lambda.tf              # zip packaging, log groups, functions
    ├── apigateway.tf          # HTTP API, routes, integrations, permissions, CORS
    └── outputs.tf             # api_url, table_name, test_command
```

---

## Prerequisites

- An AWS account and an IAM user (not root) configured with `aws configure`
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5
- [AWS CLI](https://aws.amazon.com/cli/)
- Python 3 (only needed to serve the frontend locally)

Verify your setup:

```bash
aws sts get-caller-identity
terraform -version
```

> **Tip:** Set up an AWS Budget alert (for example $5) before deploying anything.

---

## Deploy

```bash
cd terraform
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

When `apply` finishes, Terraform prints the outputs, including `api_url`.

### Connect the frontend

Create `frontend/config.js` by hand and paste your `api_url` output (without a trailing slash):

```js
window.API_URL = "https://<api-id>.execute-api.ap-south-1.amazonaws.com";
```

If you already created resources with the same names manually in the AWS Console, delete them first or change `project_name` in `variables.tf`; otherwise Terraform fails with "already exists" errors.

---

## Test

### 1. From the terminal

Use the `test_command` output, or run:

```bash
curl -X POST https://<api-id>.execute-api.ap-south-1.amazonaws.com/shorten \
  -H "Content-Type: application/json" \
  -d '{"url": "https://aws.amazon.com"}'
```

Expected response:

```json
{"short_code": "aB3xK9q", "short_url": "https://<api-id>.execute-api.ap-south-1.amazonaws.com/aB3xK9q"}
```

Open the `short_url` in a browser, or check the redirect from the terminal:

```bash
curl -i https://<api-id>.execute-api.ap-south-1.amazonaws.com/aB3xK9q
# HTTP/2 302
# location: https://aws.amazon.com
```

### 2. From the frontend

Serve the frontend over HTTP (do not open the file directly):

```bash
cd frontend
python3 -m http.server 5500
```

Open <http://localhost:5500>, paste a URL, and click **Shorten**.

> The page's origin must be listed in `allowed_origins` in `terraform/variables.tf` (default: `http://localhost:5500` and `http://127.0.0.1:5500`). If you use another port, update it and run `terraform apply` again, otherwise the browser blocks the request with a CORS error.

---

## Configuration

| Variable | Default | Description |
|---|---|---|
| `aws_region` | `ap-south-1` | Region to deploy into |
| `project_name` | `url-shortener` | Prefix for all resource names |
| `allowed_origins` | `["http://localhost:5500", "http://127.0.0.1:5500"]` | Frontend origins allowed by CORS |
| `log_retention_days` | `7` | CloudWatch log retention |

Override a value on the command line:

```bash
terraform apply -var="aws_region=us-east-1"
```

---

## Design decisions

- **Separate Lambda per job.** Creating and redirecting scale and fail independently, and each gets its own IAM role.
- **Least-privilege IAM.** `create_url` can only `PutItem`; `redirect` can only `UpdateItem`, both on this one table.
- **DynamoDB on-demand billing.** No capacity planning, and cost is close to zero at low traffic.
- **Conditional writes.** `attribute_not_exists(short_code)` prevents a collision from overwriting an existing link; the Lambda retries with a new code.
- **302 instead of 301.** A 301 is cached by browsers, so repeat visits would skip the Lambda and clicks would not be counted.
- **Atomic click counter.** `UpdateItem` with `ADD` increments and fetches the item in a single call, and the `attribute_exists` condition stops it from creating empty items for unknown codes.
- **HTTP API instead of REST API.** Cheaper and simpler for this use case.
- **Throttling on the API stage** for basic abuse protection.

---

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| "blocked by CORS policy" in the browser console | Frontend origin not in `allowed_origins`, or the page was opened as a `file://` URL |
| `500 Internal Server Error` from the API | Missing `aws_lambda_permission`, or a Lambda runtime error; check CloudWatch Logs |
| `404` on a short link | The code doesn't exist in the table |
| "already exists" during `apply` | Same-named resources created earlier in the Console |
| Frontend says "API URL is not configured" | `frontend/config.js` is missing or empty; create it with your `api_url` |

Logs are in CloudWatch under `/aws/lambda/url-shortener-create-url` and `/aws/lambda/url-shortener-redirect`.

---

## Cost

Everything used here has an always-free or pay-per-request pricing model (Lambda, API Gateway HTTP API, DynamoDB on-demand, CloudWatch Logs). For learning-level traffic the cost should be negligible, but check current AWS pricing for your region.

---

## Clean up

Remove everything Terraform created:

```bash
cd terraform
terraform destroy
```

---

## Possible improvements

- Remote Terraform state in S3 with locking
- CI/CD with GitHub Actions (`plan` on pull requests, `apply` on merge, using OIDC)
- Let Terraform generate `frontend/config.js` automatically (`templatefile` + `local_file`)
- Host the frontend on S3 + CloudFront
- Custom short domain with Route 53 and ACM
- Link expiry using DynamoDB TTL
- CloudWatch alarm on Lambda errors
- Refactor into Terraform modules