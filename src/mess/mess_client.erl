%%%----FILE mess_client.erl----

%%% The client process which runs on each user node

-module(mess_client).
-export([client/2]).
-include("include/mess_interface.hrl").

client(Server_Node, Name) ->
    % A process registered on another node with a name (atom)
    % can only be sent messages using a tuple with its name and
    % the node name (`{RegName, NodeName}`).
    {messenger, Server_Node} ! #logon{client_pid = self(), username = Name},
    await_result(),
    %% client `server` (process) loop
    client(Server_Node).

client(Server_Node) ->
    receive
        logoff ->
            % Since the server catches the exits,
            % the client process no longer needs
            % to send it a `logoff` message.
            % {messenger, Server_Node} ! {self(), logoff},
            exit(normal);
        #message_to{to_name = ToName, message = Message} ->
            {messenger, Server_Node} !
                #message{client_pid = self(), to_name = ToName, message = Message},
            await_result();
        #message_from{from_name = FromName, message = Message} ->
            io:format("Message from ~p: ~ts~n", [FromName, Message])
    end,
    client(Server_Node).

%%% wait for a response from the server.
await_result() ->
    receive
        % Stop the client
        #abort_client{message = Why} ->
            io:format("~p~n", [Why]),
            exit(normal);
        % Normal response
        #server_reply{message = What} ->
            io:format("~p~n", [What])
    after 5000 ->
        io:format("No response from server~n"),
        exit(timeout)
    end.
