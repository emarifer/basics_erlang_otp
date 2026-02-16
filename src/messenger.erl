%%% Message passing utility.
%%% User interface:
%%% logon(Name)
%%%     One user at a time can log in from each Erlang node in the
%%%     system messenger: and choose a suitable Name. If the Name
%%%     is already logged in at another node or if someone else is
%%%     already logged in at the same node, login will be rejected
%%%     with a suitable error message.
%%% logoff()
%%%     Logs off anybody at that node
%%% message(ToName, Message)
%%%     sends Message to ToName. Error messages if the user of this
%%%     function is not logged on or if ToName is not logged on at
%%%     any node.
%%%
%%% One node in the network of Erlang nodes runs a server which maintains
%%% data about the logged on users. The server is registered as "messenger"
%%% Each node where there is a user logged on runs a client process registered
%%% as "mess_client"
%%%
%%% Protocol between the client processes and the server
%%% ----------------------------------------------------
%%%
%%% To server: {ClientPid, logon, UserName}
%%% Reply {messenger, stop, user_exists_at_other_node} stops the client
%%% Reply {messenger, logged_on} logon was successful
%%%
%%% When the client terminates for some reason
%%% To server: {'EXIT', ClientPid, Reason}
%%%
%%% To server: {ClientPid, message_to, ToName, Message} send a message
%%% Reply: {messenger, stop, you_are_not_logged_on} stops the client
%%% Reply: {messenger, receiver_not_found} no user with this name logged on
%%% Reply: {messenger, sent} Message has been sent (but no guarantee)
%%%
%%% To client: {message_from, Name, Message},
%%%
%%% Protocol between the "commands" and the client
%%% ----------------------------------------------
%%%
%%% Started: messenger:client(Server_Node, Name)
%%% To client: logoff
%%% To client: {message_to, ToName, Message}
%%%
%%% Configuration: change the server_node() function to return the
%%% name of the node where the messenger server runs

-module(messenger).

-export([server/0, start_server/0, logon/1, logoff/0, message/2, client/2]).

%%% Change the function below to return the name of the node where the
%%% messenger server runs
server_node() ->
    'server@enrique-LMint'.

%%% This is the server process for the "messenger"
%%% the user list has the format [{ClientPid1, Name1},{ClientPid22, Name2},...]
server() ->
    process_flag(trap_exit, true),
    server([]).

server(User_List) ->
    receive
        {From, logon, Name} ->
            New_User_List = server_logon(From, Name, User_List),
            server(New_User_List);
        {'EXIT', From, _} ->
            New_User_List = server_logoff(From, User_List),
            server(New_User_List);
        {From, message_to, To, Message} ->
            server_transfer(From, To, Message, User_List),
            io:format("list is now: ~p~n", [User_List]),
            server(User_List)
    end.

%%% Start the server
start_server() ->
    % observer:start(),
    register(messenger, spawn(messenger, server, [])).

%%% Server adds a new user to the user list
server_logon(From, Name, User_List) ->
    %% check if logged on anywhere else
    case lists:keymember(Name, 2, User_List) of
        true ->
            %reject logon
            From ! {messenger, stop, user_exists_at_other_node},
            User_List;
        false ->
            From ! {messenger, logged_on},
            % We link the server process to the client process so that the
            % server can catch the client's output for any reason.
            link(From),
            %add user to the list
            [{From, Name} | User_List]
    end.

%%% Server deletes a user from the user list
server_logoff(From, User_List) -> lists:keydelete(From, 1, User_List).

%%% Server transfers a message between user
server_transfer(From, To, Message, User_List) ->
    %% check that the user is logged on and who he is
    case lists:keysearch(From, 1, User_List) of
        false ->
            From ! {messenger, stop, you_are_not_logged_on};
        {value, {From, Name}} ->
            server_transfer(From, Name, To, Message, User_List)
    end.
%%% If the user exists, send the message
server_transfer(From, Name, To, Message, User_List) ->
    %% Find the receiver and send the message
    case lists:keysearch(To, 2, User_List) of
        false ->
            From ! {messenger, receiver_not_found};
        {value, {ToPid, To}} ->
            ToPid ! {message_from, Name, Message},
            From ! {messenger, sent}
    end.

%%% User Commands
logon(Name) ->
    % When requesting the server to log us in, with the name we passed,
    % the function will check, with `whereis/1`,
    % if the registration name `mess_client` is registered
    % in the shell process of the current node
    case whereis(mess_client) of
        undefined ->
            register(mess_client, spawn(messenger, client, [server_node(), Name]));
        _ ->
            already_logged_on
    end.

logoff() -> mess_client ! logoff.

message(ToName, Message) ->
    % Test if the client is running
    case whereis(mess_client) of
        undefined ->
            not_logged_on;
        _ ->
            % From this function, we send a message to the client process so
            % that it can communicate with the server and tell it that it wants
            % to send a message to a recipient and its content.
            mess_client ! {message_to, ToName, Message},
            ok
    end.

%%% The client process which runs on each server node
client(Server_Node, Name) ->
    % A process registered on another node with a name (atom)
    % can only be sent messages using a tuple with its name and
    % the node name (`{RegName, NodeName}`).
    {messenger, Server_Node} ! {self(), logon, Name},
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
        {message_to, ToName, Message} ->
            {messenger, Server_Node} ! {self(), message_to, ToName, Message},
            await_result();
        {message_from, FromName, Message} ->
            io:format("Message from ~p: ~ts~n", [FromName, Message])
    end,
    client(Server_Node).

%%% wait for a response from the server
await_result() ->
    receive
        % Stop the client
        {messenger, stop, Why} ->
            io:format("~p~n", [Why]),
            exit(normal);
        % Normal response
        {messenger, What} ->
            io:format("~p~n", [What])
    after 5000 ->
        io:format("No response from server~n"),
        exit(timeout)
    end.

% IMPORTANT:
% Get AST from module:
% epp:parse_file("src/messenger.erl", []). OR ==>
% epp_dodger:parse_file("src/messenger.erl").
% See: https://stackoverflow.com/questions/65852473/erlang-modules-syntax-tree-with-eppparse-file-is-not-full-and-erl-parseparse
% See: https://www.erlang.org/doc/apps/syntax_tools/epp_dodger.html#parse_file/2

% USE:
% Start a shell with the short name server@enrique-LMint:
% rebar3 shell --sname server
% Start the server process:
% (server@enrique-LMint)1> messenger:start_server().
% true
% Start as many shells as desired in other terminals and log in to them:
% rebar3 shell --sname other1
% (other1@enrique-LMint)1> messenger:logon(joe).
% true
% logged_on
% rebar3 shell --sname other2
% (other2@enrique-LMint)1> messenger:logon(robert).
% true
% logged_on
% Start sending messages:
% (other2@enrique-LMint)2> messenger:message(joe, "Hello, Joe 😀!!").
% ok
% sent
% Message from joe: "Hello, Joe 😀!!"
% (other1@enrique-LMint)2> messenger:message(robert, "Hello, Robert!!").
% ok
% sent
% Log out:
% (other1@enrique-LMint)3> messenger:logoff().
% logoff
% Now Robert tries to send a message to Joe:
% Message from joe: "Hello, Robert!!"
% (other2@enrique-LMint)3> messenger:message(joe, "Are you still there, Joe?").
% ok
% receiver_not_found <== %(Joe had already logged out)
% 
% 
% REFERENCE:
% https://www.erlang.org/doc/system/conc_prog.html#a-larger-example
% `whereis/1` & `group_leader`:
% https://www.erlang.org/docs/28/apps/erts/erlang.html#group_leader/0
% https://www.erlang.org/docs/28/apps/erts/erlang.html#whereis/1
% When is an Erlang process a shell? ==>
% https://erikarow.land/notes/erlang-process-shell
% https://www.openmymind.net/Elixir-A-Little-Beyond-The-Basics-Part-6-processes/
% https://medium.com/elemental-elixir/elixir-otp-basics-of-processes-d3437607d12b
