# Detailed Blog

Bridging Vault and Kubernetes: Building a Custom Operator for Secrets Synchronization/Rotation — Zero Downtime (HashiCorp Vault + Operator + K8s + SpringBoot): 
https://pankajtechblogs.dev/bridging-vault-and-kubernetes-building-a-custom-operator-for-secrets-synchronization-rotation-b328861188d5

# Personal Sample Operator Sync

Spring Boot 4.x application demonstrating dynamic Kubernetes Secret refresh using `@RefreshScope` and Spring Cloud Kubernetes.

---

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         Kubernetes Cluster                       │
│                                                                   │
│  ┌────────────────────┐          ┌──────────────────────┐       │
│  │   Kubernetes API   │          │   Kubernetes Secret  │       │
│  │      Server        │◄─────────│     my-secrets       │       │
│  └─────────┬──────────┘          │  - username          │       │
│            │                      │  - password          │       │
│            │ RBAC                 │  - ldap.user         │       │
│            │ (get/list/watch)     │  - ldap.password     │       │
│            │                      └──────────────────────┘       │
│            │                                                      │
│            ▼                                                      │
│  ┌─────────────────────────────────────────────────┐            │
│  │           Spring Boot Application Pod            │            │
│  │                                                   │            │
│  │  ┌────────────────────────────────────────────┐ │            │
│  │  │   Spring Cloud Kubernetes Client Config   │ │            │
│  │  │   - Reads secrets via K8s API             │ │            │
│  │  │   - Watches for secret changes (event)    │ │            │
│  │  │   - Triggers refresh on change            │ │            │
│  │  └──────────────┬─────────────────────────────┘ │            │
│  │                 │                                 │            │
│  │                 ▼                                 │            │
│  │  ┌────────────────────────────────────────────┐ │            │
│  │  │      Spring Environment PropertySource     │ │            │
│  │  │      (kubernetes:// import)                │ │            │
│  │  └──────────────┬─────────────────────────────┘ │            │
│  │                 │                                 │            │
│  │                 ▼                                 │            │
│  │  ┌────────────────────────────────────────────┐ │            │
│  │  │      @RefreshScope Beans                   │ │            │
│  │  │      - TestService                         │ │            │
│  │  │        @Value("${username}")               │ │            │
│  │  │        @Value("${password}")               │ │            │
│  │  │        @Value("${ldap.user}")              │ │            │
│  │  │        @Value("${ldap.password}")          │ │            │
│  │  └──────────────┬─────────────────────────────┘ │            │
│  │                 │                                 │            │
│  │                 ▼                                 │            │
│  │  ┌────────────────────────────────────────────┐ │            │
│  │  │      REST Endpoints                        │ │            │
│  │  │      GET  /sync/values                     │ │            │
│  │  │      POST /actuator/refresh                │ │            │
│  │  └────────────────────────────────────────────┘ │            │
│  │                                                   │            │
│  └───────────────────────────────────────────────────┘            │
│                                                                   │
└─────────────────────────────────────────────────────────────────┘
```

---

## How It Works

### 1. **Secret Loading at Startup**
- `spring.config.import=optional:kubernetes://` tells Spring Boot to load properties from Kubernetes API
- Spring Cloud Kubernetes reads the `my-secrets` secret from the `app` namespace
- Secret keys become available as Spring properties (`username`, `password`, `ldap.user`, `ldap.password`)

### 2. **Property Injection**
- `@Value` annotations in `TestService` inject secret values into bean fields
- `@RefreshScope` marks the bean as refreshable (can be destroyed and recreated)

### 3. **Dynamic Refresh (Two Modes)**

**Automatic Refresh:**
- `spring.cloud.kubernetes.reload.enabled=true` + `mode=event`
- Watches Kubernetes API for secret changes using K8s event stream
- Automatically triggers refresh within ~5 seconds when secret changes

**Manual Refresh:**
- Call `POST /actuator/refresh`
- Re-reads secrets from K8s API immediately
- Destroys and recreates all `@RefreshScope` beans with new values

### 4. **RBAC Permissions**
- ServiceAccount `default` in namespace `app` has a Role granting:
  - `get`, `list`, `watch` on `secrets`
  - `get`, `list`, `watch` on `configmaps`
- Without these permissions, the K8s API calls fail with 403 Forbidden

---

## Key Components

| Component | Purpose |
|-----------|---------|
| **Spring Boot 4.0.2** | Application framework |
| **Spring Cloud Kubernetes Client Config 5.0.1** | Reads secrets/configmaps via K8s API |
| **Spring Cloud Context 5.0.1** | Provides `@RefreshScope` and `/actuator/refresh` |
| **Kubernetes Secret `my-secrets`** | Stores sensitive config (username, password, ldap.user, ldap.password) |
| **RBAC Role `secret-reader`** | Grants API permissions to read secrets/configmaps |
| **TestService** | `@RefreshScope` bean consuming secret values |
| **TestController** | REST endpoint to retrieve current secret values |

---

## Configuration

### application.properties
```properties
spring.config.import=optional:kubernetes://

spring.cloud.kubernetes.reload.enabled=true
spring.cloud.kubernetes.reload.monitoring-secrets=true
spring.cloud.kubernetes.reload.mode=event
spring.cloud.kubernetes.reload.strategy=refresh

spring.cloud.kubernetes.secrets.enabled=true
spring.cloud.kubernetes.secrets.name=my-secrets
spring.cloud.kubernetes.secrets.namespace=app

management.endpoints.web.exposure.include=health,info,refresh
```

### deployment.yaml
- **Role**: `secret-reader` with permissions on secrets/configmaps
- **RoleBinding**: Binds `secret-reader` to `default` ServiceAccount
- **Deployment**: Runs the Spring Boot app in namespace `app`

---

## Testing the Refresh Flow

### 1. Check current values
```bash
curl http://<pod-ip>:8080/sync/values
# Output: myuser:mypass || myldapuser:myldappass
```

### 2. Update the Kubernetes Secret
```bash
kubectl edit secret my-secrets -n app
# Change username from "myuser" to "newuser"
```

### 3. Trigger refresh (manual)
```bash
curl -X POST http://<pod-ip>:8080/actuator/refresh
```

Or wait ~5 seconds for automatic refresh (event-driven).

### 4. Verify updated values
```bash
curl http://<pod-ip>:8080/sync/values
# Output: newuser:mypass || myldapuser:myldappass
```

---

## Why Environment Variables Don't Work

**Before:** Secrets injected as env vars using `valueFrom.secretKeyRef`
- Env vars are set once at pod startup
- Cannot change for the lifetime of the JVM process
- Calling `/actuator/refresh` has no effect

**After:** Secrets read via Kubernetes API
- PropertySource reads from K8s API on demand
- Can be re-read when refresh is triggered
- `@RefreshScope` beans destroyed and recreated with new values

---

## Dependencies

```xml
<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-starter-kubernetes-client-config</artifactId>
    <version>5.0.1</version>
</dependency>

<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-context</artifactId>
    <version>5.0.1</version>
</dependency>

<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-actuator</artifactId>
</dependency>
```

---

## RBAC Requirements

The pod's ServiceAccount needs these permissions:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: secret-reader
  namespace: app
rules:
- apiGroups: [""]
  resources: ["secrets", "configmaps"]
  verbs: ["get", "list", "watch"]
```

Verify permissions:
```bash
kubectl auth can-i list secrets --as=system:serviceaccount:app:default -n app
kubectl auth can-i list configmaps --as=system:serviceaccount:app:default -n app
```

Both should return `yes`.

---

## Deployment

```bash
# Apply RBAC and deployment
kubectl apply -f deployment.yaml -n app

# Verify pod is running
kubectl get pods -n app

# Check logs
kubectl logs -f <pod-name> -n app

# Port-forward to test locally
kubectl port-forward <pod-name> 8080:8080 -n app
```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| `Could not resolve placeholder '${password}'` | Add `spring.config.import=optional:kubernetes://` |
| `403 Forbidden` when reading secrets | Check RBAC Role and RoleBinding are applied |
| `/actuator/refresh` doesn't update values | Enable `spring.cloud.kubernetes.reload.enabled=true` |
| `configmaps is forbidden` error | Add `configmaps` to RBAC Role resources |
| Values not refreshing automatically | Check `reload.mode=event` and `monitoring-secrets=true` |

---