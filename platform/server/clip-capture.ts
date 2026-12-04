import { createHash, randomUUID } from "node:crypto";

type RequestData = Record<string, unknown>;
type Action = "StartRecord" | "StopRecord";
interface Message {
  op: number;
  d?: {
    authentication?: { salt: string; challenge: string };
    requestId?: string;
    requestStatus?: { result: boolean; comment?: string; code?: number };
    responseData?: RequestData;
  };
}

export class ObsRequestError extends Error {
  constructor(message: string, readonly code?: number) { super(message); }
}

export interface ObsConnection {
  readonly connected: boolean;
  request(action: Action): Promise<RequestData>;
  close(): void;
}

export function connectObs(password: string): Promise<ObsConnection> {
  return new Promise((resolve, reject) => {
    const socket = new WebSocket("ws://127.0.0.1:4455", "obswebsocket.json");
    let identified = false;
    let pending: {
      id: string;
      resolve: (data: RequestData) => void;
      reject: (error: Error) => void;
      timer: ReturnType<typeof setTimeout>;
    } | undefined;
    const handshake = setTimeout(() => fail(new Error("O OBS não respondeu na porta 4455.")), 10_000);

    function settle(error?: Error, data: RequestData = {}) {
      const request = pending;
      if (!request) return;
      pending = undefined;
      clearTimeout(request.timer);
      if (error) request.reject(error);
      else request.resolve(data);
    }

    function fail(error: Error) {
      clearTimeout(handshake);
      reject(error);
      settle(error);
      socket.close();
    }

    const connection: ObsConnection = {
      get connected() { return identified && socket.readyState === WebSocket.OPEN; },
      request(action) {
        return new Promise((resolveRequest, rejectRequest) => {
          if (!connection.connected || pending) {
            rejectRequest(new Error("A conexão com o OBS foi interrompida ou está ocupada."));
            return;
          }
          const id = randomUUID();
          const timer = setTimeout(() => fail(new Error("O OBS não confirmou a solicitação de gravação.")), 20_000);
          pending = { id, resolve: resolveRequest, reject: rejectRequest, timer };
          try {
            socket.send(JSON.stringify({ op: 6, d: { requestType: action, requestId: id } }));
          } catch {
            fail(new Error("Não foi possível enviar a solicitação ao OBS."));
          }
        });
      },
      close() { socket.close(); },
    };

    socket.addEventListener("error", () => {
      fail(new Error(identified ? "A conexão com o OBS foi interrompida." : "Abra o OBS e habilite o servidor WebSocket na porta 4455."));
    });
    socket.addEventListener("close", (event) => {
      clearTimeout(handshake);
      const error = new Error(!identified && event.code === 4009 ? "A senha do OBS está incorreta." : "A conexão com o OBS foi encerrada.");
      reject(error);
      settle(error);
    }, { once: true });
    socket.addEventListener("message", (event) => {
      try {
        const message = JSON.parse(String(event.data)) as Message;
        if (message.op === 0 && !identified) {
          const auth = message.d?.authentication;
          const hash = (value: string) => createHash("sha256").update(value).digest("base64");
          const authentication = auth ? hash(hash(password + auth.salt) + auth.challenge) : undefined;
          socket.send(JSON.stringify({ op: 1, d: { rpcVersion: 1, eventSubscriptions: 0, authentication } }));
        } else if (message.op === 2 && !identified) {
          identified = true;
          clearTimeout(handshake);
          resolve(connection);
        } else if (message.op === 7 && pending && message.d?.requestId === pending.id) {
          const { requestStatus, responseData } = message.d;
          settle(requestStatus?.result ? undefined
            : new ObsRequestError(requestStatus?.comment || "O OBS recusou o pedido de gravação.", requestStatus?.code), responseData);
        }
      } catch (error) {
        fail(error instanceof Error ? error : new Error("Resposta inválida do OBS."));
      }
    });
  });
}
