Loads everyday apps into memory after login, for a slow disk. One file manager opened in 1.4 s instead of 7.8 s.
- Service: `cu29-warm`. Off: `systemctl --user disable --now cu29-warm`
- It learns by itself which program files you use. Not needed on an SSD.
