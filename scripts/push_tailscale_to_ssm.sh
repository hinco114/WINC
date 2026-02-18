aws ssm put-parameter \
  --name "/winc/tailscale/authkey" \
  --type "SecureString" \
  --value "$TAILSCALE_AUTHKEY" \
  --overwrite