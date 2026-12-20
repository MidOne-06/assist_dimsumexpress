<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use App\Support\PoliticaContrasena;

class MobileSessionController extends Controller
{
    private const TOKEN_DAYS = 30;

    public function configurePin(Request $request): JsonResponse
    {
        /** @var User $usuario */
        $usuario = $request->user();
        $data = $request->validate([
            'pin' => ['required', 'digits:6'],
            'dispositivo' => ['nullable', 'string', 'max:80'],
        ]);
        $usuario->forceFill([
            'mobile_pin_hash' => Hash::make((string) $data['pin']),
            'mobile_pin_device' => null,
            'mobile_pin_failed_attempts' => 0,
            'mobile_pin_locked_until' => null,
        ])->save();
        return response()->json(['mensaje' => 'PIN configurado correctamente.']);
    }

    public function pinLogin(Request $request): JsonResponse
    {
        $data = $request->validate([
            'pin' => ['required', 'digits:6'],
            'email' => ['required', 'email'],
        ]);
        $usuario = User::query()->whereRaw('LOWER(email) = ?', [mb_strtolower(trim((string) $data['email']))])->first();
        if (! $usuario || ! $usuario->mobile_pin_hash || ($usuario->mobile_pin_locked_until && now()->lessThan($usuario->mobile_pin_locked_until))) {
            throw ValidationException::withMessages(['pin' => 'PIN no disponible.']);
        }
        if (! Hash::check((string) $data['pin'], $usuario->mobile_pin_hash)) {
            $intentos = (int) $usuario->mobile_pin_failed_attempts + 1;
            $usuario->forceFill(['mobile_pin_failed_attempts' => $intentos, 'mobile_pin_locked_until' => $intentos >= 5 ? now()->addMinutes(15) : null])->save();
            throw ValidationException::withMessages(['pin' => 'PIN incorrecto.']);
        }
        $usuario->forceFill(['mobile_pin_failed_attempts' => 0, 'mobile_pin_locked_until' => null])->save();
        $usuario->load('colaborador');
        $accesos = $this->accesos($usuario);
        $token = $usuario->createToken('mobile:pin', ['mobile:access'], now()->addDays(self::TOKEN_DAYS));
        return response()->json(['token' => $token->plainTextToken, 'usuario' => $this->perfil($usuario, $accesos)], 201);
    }


    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
            'dispositivo' => ['required', 'string', 'max:80'],
        ]);

        $email = mb_strtolower(trim((string) $data['email']));
        /**
         * El origen de datos histórico conserva algunos correos con mayúsculas.
         * La app móvil debe tratarlos igual que el acceso web: sin distinguir
         * entre mayúsculas y minúsculas.
         */
        $usuario = User::query()->whereRaw('LOWER(email) = ?', [$email])->first();

        if (! $usuario || ! Hash::check((string) $data['password'], $usuario->password)) {
            throw ValidationException::withMessages([
                'email' => 'Ese correo y contraseña no coinciden con nuestros registros.',
            ]);
        }

        $usuario->load('colaborador');

        if (! $usuario->estaActivoParaAcceso()) {
            throw ValidationException::withMessages([
                'email' => 'Esta cuenta no está disponible. Consulta con tu supervisor.',
            ]);
        }

        $accesos = $this->accesos($usuario);
        if (! $accesos['marcacion'] && ! $accesos['visitas']) {
            return response()->json([
                'message' => 'Esta cuenta no tiene una operación móvil habilitada.',
            ], 403);
        }

        $nombreDispositivo = 'mobile:'.trim((string) $data['dispositivo']);
        // Renovar sólo este equipo evita acumular tokens al actualizar la app,
        // sin cerrar las sesiones de los demás dispositivos autorizados.
        $usuario->tokens()->where('name', $nombreDispositivo)->delete();
        $nuevoToken = $usuario->createToken(
            $nombreDispositivo,
            ['mobile:access'],
            now()->addDays(self::TOKEN_DAYS),
        );

        return response()->json([
            'token' => $nuevoToken->plainTextToken,
            'vence_en' => $nuevoToken->accessToken->expires_at?->toIso8601String(),
            'usuario' => $this->perfil($usuario, $accesos),
        ], 201);
    }

    public function show(Request $request): JsonResponse
    {
        /** @var User $usuario */
        $usuario = $request->user();
        $usuario->loadMissing('colaborador');

        return response()->json(['usuario' => $this->perfil($usuario, $this->accesos($usuario))]);
    }

    public function destroy(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json([], 204);
    }

    public function updatePassword(Request $request): JsonResponse
    {
        /** @var User $usuario */
        $usuario = $request->user();
        $data = $request->validate([
            'actual' => ['required', 'string'],
            'nueva' => ['required', 'string', 'confirmed', PoliticaContrasena::regla()],
        ]);

        if (! Hash::check((string) $data['actual'], (string) $usuario->password)) {
            throw ValidationException::withMessages(['actual' => 'La contraseña actual no coincide.']);
        }

        $usuario->restablecerContrasena((string) $data['nueva'], $usuario->id);

        return response()->json(['mensaje' => 'Contraseña actualizada correctamente.']);
    }

    public function updateAvatar(Request $request): JsonResponse
    {
        /** @var User $usuario */
        $usuario = $request->user();
        $data = $request->validate([
            'avatar' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
        ]);

        if ($usuario->avatar_path) {
            Storage::disk('public')->delete($usuario->avatar_path);
        }

        $usuario->forceFill([
            'avatar_path' => $data['avatar']->store('avatars', 'public'),
        ])->save();

        return response()->json(['avatar_url' => $this->avatarUrl($usuario)]);
    }

    /** @return array{marcacion: bool, visitas: bool} */
    private function accesos(User $usuario): array
    {
        return [
            'marcacion' => (bool) $usuario->colaborador?->activo && $usuario->can('Registrar:Marcacion'),
            'visitas' => $usuario->hasRole('supervisor') && $usuario->can('Registrar:VisitaSupervisor'),
        ];
    }

    /** @param array{marcacion: bool, visitas: bool} $accesos */
    private function perfil(User $usuario, array $accesos): array
    {
        return [
            'id' => $usuario->id,
            'email' => $usuario->email,
            'nombre' => trim((string) ($usuario->colaborador?->nombre_completo ?: $usuario->name)),
            'accesos' => $accesos,
            'avatar_url' => $this->avatarUrl($usuario),
        ];
    }

    private function avatarUrl(User $usuario): ?string
    {
        return $usuario->avatar_path ? Storage::disk('public')->url($usuario->avatar_path) : null;
    }
}
