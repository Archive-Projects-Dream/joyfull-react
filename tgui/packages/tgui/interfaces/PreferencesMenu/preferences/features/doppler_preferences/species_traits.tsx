import {
  type FeatureChoiced,
  type FeatureChoicedServerData,
  type FeatureValueProps,
} from '../base';
import { FeatureDropdownInput } from '../dropdowns';

// [HORIZON-EDIT] DOPPLER_CUSTOMIZATION
export const feature_animalistic: FeatureChoiced = {
  name: 'Animalistic trait',
  component: (
    props: FeatureValueProps<string, string, FeatureChoicedServerData>,
  ) => {
    return <FeatureDropdownInput buttons {...props} />;
  },
};
// [/HORIZON-EDIT]
