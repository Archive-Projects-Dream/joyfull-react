import { useEffect, useMemo, useState } from 'react';
import {
  Box,
  Button,
  NoticeBox,
  NumberInput,
  Section,
  Stack,
  Tabs,
} from 'tgui-core/components';
import { fetchRetry } from 'tgui-core/http';

import { resolveAsset } from '../../../assets';
import { useBackend } from '../../../backend';
import { Window } from '../../../layouts';
import { MapView, type Overlays } from './MapView';
import { decodeLevel, levelName, templatesOn } from './render';
import { OBJECT_KINDS, type Preview, type StudioData } from './types';

const SIZE_PRESETS = [64, 128, 192, 250];

/** Fetches the preview asset the server currently names. */
function usePreview(asset: string | null) {
  const [preview, setPreview] = useState<Preview | null>(null);
  const [error, setError] = useState('');
  useEffect(() => {
    let cancelled = false;
    setError('');
    if (!asset) {
      setPreview(null);
      return;
    }
    fetchRetry(resolveAsset(asset))
      .then((response) => response.json())
      .then((payload: Preview) => {
        if (!cancelled) {
          setPreview(payload);
        }
      })
      .catch((reason) => {
        if (!cancelled) {
          setPreview(null);
          setError(`Не удалось получить превью: ${reason}`);
        }
      });
    return () => {
      cancelled = true;
    };
  }, [asset]);
  return { preview, error };
}

export const PlanetGenStudio = () => {
  const { act, data } = useBackend<StudioData>();
  const { preview, error } = usePreview(data.preview_asset);
  const busy = data.status_phase === 'busy';

  const [size, setSize] = useState(data.size);
  const [seed, setSeed] = useState(data.seed);
  useEffect(() => setSize(data.size), [data.size]);
  useEffect(() => setSeed(data.seed), [data.seed]);

  const [level, setLevel] = useState(3);
  const [hover, setHover] = useState('');
  const [overlays, setOverlays] = useState<Overlays>({
    docks: true,
    templates: true,
    objects: new Set([1, 2, 3, 4]),
  });

  const levels = useMemo(
    () => preview?.levels.map((l) => decodeLevel(l.rows, preview.size)) ?? [],
    [preview],
  );
  // A new preview may have fewer sky levels than the previous one.
  const shown = Math.min(level, levels.length - 1);

  function generate(planet: string, newSeed: number) {
    act('generate', { planet, size, seed: newSeed });
  }

  function toggleKind(kind: number) {
    const objects = new Set(overlays.objects);
    if (!objects.delete(kind)) {
      objects.add(kind);
    }
    setOverlays({ ...overlays, objects });
  }

  return (
    <Window title="Planet Gen Studio" width={1180} height={820}>
      <Window.Content>
        <Stack fill>
          <Stack.Item basis="270px">
            <Section fill scrollable>
              <Box mb={1}>
                {data.types.map((type) => (
                  <Button
                    key={type}
                    width="48%"
                    disabled={busy}
                    selected={type === data.planet_type}
                    onClick={() => generate(type, seed)}
                  >
                    {type}
                  </Button>
                ))}
              </Box>
              <Box color="label">Размер</Box>
              <Box mb={1}>
                {SIZE_PRESETS.filter((p) => p <= data.max_size).map((p) => (
                  <Button
                    key={p}
                    selected={p === size}
                    disabled={busy}
                    onClick={() => setSize(p)}
                  >
                    {p}
                  </Button>
                ))}
                <NumberInput
                  value={size}
                  minValue={data.min_size}
                  maxValue={data.max_size}
                  step={1}
                  width="60px"
                  disabled={busy}
                  onChange={setSize}
                />
              </Box>
              <Box color="label">Сид</Box>
              <Box mb={1}>
                <NumberInput
                  value={seed}
                  minValue={1}
                  maxValue={data.max_seed}
                  step={1}
                  width="90px"
                  disabled={busy}
                  onChange={setSeed}
                />
                <Button
                  icon="dice"
                  disabled={busy}
                  tooltip="Новый сид и сразу генерация"
                  onClick={() =>
                    generate(
                      data.planet_type,
                      1 + Math.floor(Math.random() * data.max_seed),
                    )
                  }
                />
              </Box>
              <Button
                fluid
                icon="bolt"
                color="orange"
                disabled={busy}
                onClick={() => generate(data.planet_type, seed)}
              >
                Сгенерировать
              </Button>
              <Box mt={1}>
                <Button
                  icon="rocket"
                  disabled={busy || !data.preview_asset}
                  onClick={() => act('load')}
                >
                  В мир
                </Button>
                <Button
                  icon="crosshairs"
                  disabled={busy || !data.loaded}
                  onClick={() => act('jump')}
                >
                  Телепорт
                </Button>
                <Button
                  icon="sign-out-alt"
                  disabled={busy || !data.loaded}
                  onClick={() => act('unload')}
                >
                  Выгрузить
                </Button>
                <Button
                  icon="download"
                  disabled={busy || !data.preview_asset}
                  onClick={() => act('export')}
                >
                  Экспорт DMM
                </Button>
              </Box>
              <Box mt={2} color="label">
                Слои
              </Box>
              <Button.Checkbox
                checked={overlays.docks}
                onClick={() =>
                  setOverlays({ ...overlays, docks: !overlays.docks })
                }
              >
                Доки
              </Button.Checkbox>
              <Button.Checkbox
                checked={overlays.templates}
                onClick={() =>
                  setOverlays({ ...overlays, templates: !overlays.templates })
                }
              >
                Шаблоны
              </Button.Checkbox>
              {OBJECT_KINDS.map((kind, index) => (
                <Button.Checkbox
                  key={kind.name}
                  checked={overlays.objects.has(index + 1)}
                  onClick={() => toggleKind(index + 1)}
                >
                  <Box as="span" style={{ color: kind.color }}>
                    ■{' '}
                  </Box>
                  {kind.name}
                </Button.Checkbox>
              ))}
              {preview && shown >= 0 && (
                <>
                  <Box mt={2} color="label">
                    Шаблоны на уровне
                  </Box>
                  {templatesOn(preview, shown + 1).map((t) => (
                    <Box key={`${t.name} ${t.x1} ${t.y1}`}>
                      {t.name} ({t.x1}, {t.y1})
                    </Box>
                  ))}
                </>
              )}
            </Section>
          </Stack.Item>
          <Stack.Item grow basis={0}>
            <Stack vertical fill>
              <Stack.Item>
                <Tabs>
                  {levels
                    .map((_, index) => index)
                    .reverse()
                    .map((index) => (
                      <Tabs.Tab
                        key={index}
                        selected={index === shown}
                        onClick={() => setLevel(index)}
                      >
                        {preview && levelName(preview, index)}
                      </Tabs.Tab>
                    ))}
                </Tabs>
              </Stack.Item>
              <Stack.Item grow position="relative">
                {preview && shown >= 0 ? (
                  <MapView
                    preview={preview}
                    levels={levels}
                    level={shown}
                    overlays={overlays}
                    onHover={setHover}
                  />
                ) : (
                  <NoticeBox info>
                    {error || 'Нет превью: выберите тип планеты.'}
                  </NoticeBox>
                )}
              </Stack.Item>
              <Stack.Item>
                <Box color={data.status_phase === 'error' ? 'bad' : 'label'}>
                  {data.status_text}
                  {preview &&
                    ` · на карте ${preview.type} ${preview.size}×${preview.size}, сид ${preview.seed}`}
                </Box>
                <Box height="1.4em">{hover}</Box>
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
