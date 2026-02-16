-module(ping_pong).

-export([pong/0, start/0]).

pong() ->
    receive
        finished ->
            io:format("Pong finished~n");
        {ping, Ping_PID} ->
            io:format("Pong received ping~n"),
            Ping_PID ! pong,
            pong()
    end.

start() ->
    % We start the process that executes `pong/0`,
    % which waits to receive messages from `ping`.
    Pong_PID = spawn(ping_pong, pong, []),
    % With the obtained PID we start the process for `ping`,
    % which sends and receives messages to and from `pong`.
    % spawn(ping_pong, ping, [3, Pong_PID]).
    spawn(ping, ping, [3, Pong_PID]).

% REFERENCES:
% Command `r3:do(compile).` See:
% rebar3 shell (My bad opinions - Fred Hebert):
% https://ferd.ca/rebar3-shell.html
% 
% https://www.erlang.org/doc/system/conc_prog.html#message-passing
% 
% https://marketplace.visualstudio.com/items?itemName=szTheory.erlang-formatter
% https://github.com/WhatsApp/erlfmt
