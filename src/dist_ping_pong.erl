-module(dist_ping_pong).

-export([ping/2, pong/0, start_pong/0, start_ping/1]).
% -export([ping/2, pong/0, start/1]).

ping(0, _Pong_Node) ->
    % If we add a `timeout` to the `pong` process,
    % we don't need to send it a message to terminate it.
    % {pong, Pong_Node} ! finished,
    io:format("ping finished~n");
ping(N, Pong_Node) ->
    {pong, Pong_Node} ! {ping, self()},
    receive
        pong ->
            io:format("Ping received pong~n")
    end,
    ping(N - 1, Pong_Node).

pong() ->
    receive
        finished ->
            io:format("Pong finished~n");
        {ping, Ping_PID} ->
            io:format("Pong received ping~n"),
            Ping_PID ! pong,
            pong()
    after 5000 ->
        io:format("Pong time out~n")
    end.

start_pong() ->
    register(pong, spawn(dist_ping_pong, pong, [])).

start_ping(Pong_Node) ->
    spawn(dist_ping_pong, ping, [
        3, Pong_Node
    ]).

% start(Ping_Node) ->
%     register(pong, spawn(dist_ping_pong, pong, [])),
%     % elp:ignore W0014 (cross_node_eval)
%     spawn(Ping_Node, dist_ping_pong, ping, [3, node()]).

% REFERENCES:
% https://www.erlang.org/doc/system/conc_prog.html#distributed-programming
% Thus, Erlang pids contain information about where the process executes.
% So if you know the pid of a process, the ! operator can be used to send it a
% message disregarding if the process is on the same node
% or on a different node.

% A difference is how messages are sent to a registered process on another node:
% {pong, Pong_Node} ! {ping, self()},
% 
% Start the Rebar3 shell on a node:
% rebar3 shell --sname ping (o rebar3 shell --sname pong)
% See: https://rebar3.org/docs/commands/#shell
% 
% IMPORTANT: the atom value corresponding to the `pong` node
% that we have to pass to the `start_ping/1` function
% must be in single quotes ('pong@enrique-LMint') because it is
% the only way for Erlang to accept that atom value (for the node).
% 
% Send messages to another node by starting
% the process from the current node with `spawn/4`:
% 'Assuming an Erlang system called ping (but not the "ping" process)
% has already been started on kosken, then on gollum this is done:
% (pong@enrique-LMint)1> dist_ping_pong:start('ping@enrique-LMint').'
% <15637.205.0>
% Pong received ping
% Ping received pong
% Pong received ping
% Ping received pong
% Pong received ping
% Ping received pong
% Pong finished
% ping finished
% (pong@enrique-LMint)2>
% 'Notice that all the output is received on gollum ('ping@enrique-LMint').
% This is because the I/O system finds out where
% the process is spawned from and sends all output there.'
% In relation to this, see:
% https://www.erlang.org/docs/28/apps/erts/erlang.html#group_leader/0
% When is an Erlang process a shell? ==>
% https://erikarow.land/notes/erlang-process-shell
% https://medium.com/elemental-elixir/elixir-otp-basics-of-processes-d3437607d12b
% https://www.openmymind.net/Elixir-A-Little-Beyond-The-Basics-Part-6-processes/
