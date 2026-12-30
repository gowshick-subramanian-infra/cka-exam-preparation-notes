# 00: Exam basics

## Format

- Hands-on: you solve tasks on live clusters from a terminal.
- 2 hours.
- Some official documentation can be opened during the exam. Check the current candidate handbook for the allowed sites and the pass mark.

## Set up your shell

```bash
alias k=kubectl
export do="--dry-run=client -o yaml"
export now="--grace-period=0 --force"
```

Use `$now` only on practice pods. It skips a clean shutdown.

## Generate YAML instead of typing it

```bash
k run web --image=nginx $do > pod.yaml
k create deployment web --image=nginx --replicas=3 $do > deploy.yaml
k expose deployment web --port=80 --target-port=80 $do > svc.yaml
k create configmap app --from-literal=MODE=prod $do
k create job once --image=busybox:1.36 $do -- echo hello
k create cronjob hourly --image=busybox:1.36 --schedule="0 * * * *" $do -- date
```

## Find a field without leaving the terminal

```bash
k explain pod.spec.containers.resources
k explain networkpolicy.spec --recursive
```

## Before and after every task

1. Go to the correct host or context named in the task.
2. Check the namespace. A correct answer in the wrong namespace scores nothing.
3. Verify the result with `k get`, `k describe` or a test request.
4. Return to the starting host before the next task.

## Time management

- Do the quick tasks first and mark the long ones for later.
- If you're stuck for several minutes, move on and come back.
- Leave time at the end to verify.

## Official docs

- [kubectl quick reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [CNCF exam curriculum](https://github.com/cncf/curriculum)
