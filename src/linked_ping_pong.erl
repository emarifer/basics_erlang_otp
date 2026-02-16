-module(linked_ping_pong).

-export([start/1, ping/2, pong/0]).

ping(N, Pong_PID) ->
    link(Pong_PID),
    ping1(N, Pong_PID).

ping1(0, _) ->
    % Any process that executes exit(Reason) where Reason
    % is any Erlang term except the atom normal,
    % also has an abnormal exit.
    exit(ping);
ping1(N, Pong_PID) ->
    Pong_PID ! {ping, self()},
    receive
        pong ->
            io:format("Ping received pong~n")
    end,
    ping(N - 1, Pong_PID).

pong() ->
    process_flag(trap_exit, true),
    pong1().

pong1() ->
    receive
        {ping, Ping_PID} ->
            io:format("Pong received ping~n"),
            Ping_PID ! pong,
            pong1();
        {'EXIT', From, Reason} ->
            io:format("Pong exiting, got: ~p~n", [{'EXIT', From, Reason}])
    end.

start(Ping_Node) ->
    Pong_PID = spawn(linked_ping_pong, pong, []),

    % elp:ignore W0014 (cross_node_eval)
    spawn(Ping_Node, linked_ping_pong, ping, [3, Pong_PID]).
