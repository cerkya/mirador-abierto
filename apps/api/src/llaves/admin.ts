import { createDb } from '../db/client.js';
import { crearLlave, revocarLlave, usoPorDia } from '../db/llaves.js';
import { ejecutar } from './cli.js';

const url = process.env.DATABASE_URL;
if (!url) {
  console.error('DATABASE_URL is not set');
  process.exit(1);
}
const { db, sql } = createDb(url);
const codigo = await ejecutar(
  process.argv.slice(2),
  {
    crear: (nueva) => crearLlave(db, nueva),
    revocar: (id) => revocarLlave(db, id),
    uso: (rango) => usoPorDia(db, rango),
  },
  { out: (l) => console.log(l), err: (l) => console.error(l) },
).finally(() => sql.end());
process.exit(codigo);
