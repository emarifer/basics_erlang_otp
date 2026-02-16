%%%----FILE user_interface.erl----

%%% User interface to the messenger program (User Commands from shell).
%%% logon(Name)
%%%     One user at a time can log in from each Erlang node in the
%%%     system messenger: and choose a suitable Name. If the Name
%%%     is already logged in at another node or if someone else is
%%%     already logged in at the same node, login will be rejected
%%%     with a suitable error message.

%%% logoff()
%%%     Logs off anybody at that node.

%%% message(ToName, Message)
%%%     sends Message to ToName. Error messages if the user of this
%%%     function is not logged on or if ToName is not logged on at
%%%     any node.

-module(user_interface).
-export([logon/1, logoff/0, message/2]).
-include("include/mess_interface.hrl").
-include("include/mess_config.hrl").

logon(Name) ->
    case whereis(mess_client) of
        undefined ->
            register(
                mess_client,
                spawn(
                    % ↓↓↓ `mess_client` here is the name of the module ↓↓↓
                    mess_client,
                    client,
                    [?server_node, Name]
                )
            );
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
            mess_client ! #message_to{to_name = ToName, message = Message},
            ok
    end.

%%%----END FILE----
