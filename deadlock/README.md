# Deadlock reproduction

Run the upstream server:

```
cabal run deadlock -- server
```

Run the proxy server:

```
cabal run deadlock -- proxy
```

Run the client a couple times and wait for both the server and proxy debug msgs
to stop printing, usually paused at `HTTP2: before waitStreamWindowSizeSTM`.
Then ctrl-c the client. Repeat this about 7 to 10 times, and you'll eventually
reach a situation where the server is sitting at

```
HTTP2: before pop

HTTP2: POPPING
```

And not advancing past `POPPING`. This is typically the deadlock state.

## Notes

I needed to use a proxy server for this to easily achieve the deadlock, since it
seems necessary to keep the connection open and repeatedly terminate the client
uncleanly. I doubt this setup is required, or truly a minimal reproduction.
Needs more investigation.
